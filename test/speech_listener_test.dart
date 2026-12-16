import 'dart:convert';

import 'package:dart_counter/voice/speech_listener.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';

/// Stands in for the phone's recognizer, sending what Android would send.
class FakePhone extends SpeechToTextPlatform {
  int cancels = 0;

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<bool> initialize({debugLogging = false, List<SpeechConfigOption>? options}) async => true;

  @override
  Future<List<dynamic>> locales() async => ['en_GB:English'];

  @override
  Future<bool> listen({
    String? localeId,
    partialResults = true,
    onDevice = false,
    int listenMode = 0,
    sampleRate = 0,
    SpeechListenOptions? options,
  }) async {
    onStatus?.call('listening');
    return true;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async => cancels++;

  void hear(String words, {bool isFinal = false}) => onTextRecognition!(
    jsonEncode({
      'alternates': [
        {'recognizedWords': words, 'confidence': 0.9},
      ],
      'resultType': isFinal ? 2 : 0,
    }),
  );

  void fail(String error) => onError!(jsonEncode({'errorMsg': error, 'permanent': true}));

  void close({required bool heardAnything}) {
    onStatus!('notListening');
    onStatus!(heardAnything ? 'done' : 'doneNoResult');
  }
}

void main() {
  // The package keeps one shared recognizer, so the tests share one too.
  final phone = FakePhone();
  SpeechToTextPlatform.instance = phone;
  final listener = PhoneSpeechListener();

  SpeechOutcome? outcome;
  final live = <String>[];

  Future<void> start(WidgetTester tester) async {
    outcome = null;
    live.clear();
    listener.listen(onWords: live.add).then((o) => outcome = o);
    await tester.pump();
    await tester.pump();
  }

  Matcher heard(String words) => isA<SpeechHeard>().having((o) => o.guesses.first, 'words', words);
  Matcher failed(SpeechProblem problem) =>
      isA<SpeechFailed>().having((o) => o.problem, 'problem', problem);

  testWidgets('waits for someone who adds up before speaking', (tester) async {
    await start(tester);
    await tester.pump(const Duration(seconds: 6));
    expect(outcome, isNull);

    phone.hear('40 plus 12', isFinal: true);
    await tester.pump();
    expect(outcome, heard('40 plus 12'));
    await tester.pump(const Duration(seconds: 15));
  });

  testWidgets('a pause between darts keeps listening', (tester) async {
    await start(tester);
    phone.hear('40');
    await tester.pump(const Duration(milliseconds: 1500));
    phone.hear('40 plus 12');
    await tester.pump(const Duration(milliseconds: 1500));
    expect(outcome, isNull);
    expect(live, ['40', '40 plus 12']);

    // No final result ever comes: silence ends it and closes the microphone.
    final before = phone.cancels;
    await tester.pump(const Duration(seconds: 1));
    expect(outcome, heard('40 plus 12'));
    expect(phone.cancels, before + 1);
    await tester.pump(const Duration(seconds: 15));
  });

  testWidgets('words that arrive after the microphone closes still count', (tester) async {
    await start(tester);
    phone.close(heardAnything: false);
    await tester.pump(const Duration(seconds: 1));
    phone.hear('60', isFinal: true);
    await tester.pump();
    expect(outcome, heard('60'));
    await tester.pump(const Duration(seconds: 15));
  });

  testWidgets('silence ends with nothing heard', (tester) async {
    await start(tester);
    phone.close(heardAnything: false);
    await tester.pump(const Duration(seconds: 3));
    expect(outcome, failed(SpeechProblem.nothingHeard));
    await tester.pump(const Duration(seconds: 15));
  });

  testWidgets('tells problems apart', (tester) async {
    for (final (error, problem) in [
      ('error_speech_timeout', SpeechProblem.nothingHeard),
      ('error_network', SpeechProblem.noInternet),
      ('error_permission', SpeechProblem.noPermission),
      ('error_busy', SpeechProblem.unavailable),
    ]) {
      await start(tester);
      phone.fail(error);
      await tester.pump();
      expect(outcome, failed(problem));
    }
    await tester.pump(const Duration(seconds: 15));
  });

  testWidgets('Done talking uses what was heard so far', (tester) async {
    await start(tester);
    phone.hear('41');
    listener.finish();
    await tester.pump();
    expect(outcome, heard('41'));
    await tester.pump(const Duration(seconds: 15));
  });

  testWidgets('cancelling drops words that come in late', (tester) async {
    await start(tester);
    listener.cancel();
    await tester.pump();
    expect(outcome, failed(SpeechProblem.nothingHeard));

    await start(tester);
    phone.hear('26', isFinal: true);
    await tester.pump();
    expect(outcome, heard('26'));
    await tester.pump(const Duration(seconds: 15));
  });
}
