import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:dart_counter/voice/offline_speech_listener.dart';
import 'package:dart_counter/voice/phrase_detector.dart';
import 'package:dart_counter/voice/speech_listener.dart';
import 'package:flutter_test/flutter_test.dart';

/// [seconds] of a tone at [level], standing in for speech or room noise.
Uint8List sound(double seconds, int level) {
  final samples = Int16List((seconds * PhraseDetector.sampleRate).round());
  for (var i = 0; i < samples.length; i++) {
    samples[i] = (sin(i * 0.2) * level).round();
  }
  return samples.buffer.asUint8List();
}

Uint8List join(List<Uint8List> parts) => Uint8List.fromList([for (final p in parts) ...p]);

PhraseState feed(PhraseDetector detector, Uint8List bytes, {int chunk = 3200}) {
  var state = PhraseState.waiting;
  for (var i = 0; i < bytes.length; i += chunk) {
    state = detector.add(Uint8List.sublistView(bytes, i, min(i + chunk, bytes.length)));
  }
  return state;
}

class FakeMicrophone implements Microphone {
  bool allowed = true;
  int open = 0;
  StreamController<Uint8List>? controller;

  @override
  Future<bool> hasPermission() async => allowed;

  @override
  Future<Stream<Uint8List>> start() async {
    open++;
    return (controller = StreamController<Uint8List>()).stream;
  }

  @override
  Future<void> stop() async => open = 0;

  void play(Uint8List bytes) {
    for (var i = 0; i < bytes.length; i += 3200) {
      controller!.add(Uint8List.sublistView(bytes, i, min(i + 3200, bytes.length)));
    }
  }
}

void main() {
  const quiet = 60, talking = 6000;

  group('PhraseDetector', () {
    test('waits through quiet, then ends after a pause', () {
      final d = PhraseDetector();
      expect(feed(d, sound(3, quiet)), PhraseState.waiting);
      expect(feed(d, sound(1, talking)), PhraseState.speaking);
      expect(feed(d, sound(1, quiet)), PhraseState.speaking);
      expect(feed(d, sound(0.8, quiet)), PhraseState.finished);
      // One second of speech plus half a second either side.
      expect(d.phrase().length / PhraseDetector.sampleRate, closeTo(2, 0.2));
    });

    test('copes with someone who speaks straight away', () {
      final d = PhraseDetector();
      feed(d, sound(1, talking));
      expect(feed(d, sound(2, quiet)), PhraseState.finished);
    });

    test('ignores a dart hitting the board', () {
      final d = PhraseDetector();
      expect(feed(d, join([sound(2, quiet), sound(0.06, talking), sound(3, quiet)])), PhraseState.waiting);
    });

    test('hears a close speaker over steady noise', () {
      final d = PhraseDetector();
      expect(
        feed(d, join([sound(1, 900), sound(1, talking), sound(2, 900)])),
        PhraseState.finished,
      );
    });

    test('copes with samples split across chunks', () {
      final even = PhraseDetector(), odd = PhraseDetector();
      final bytes = join([sound(1, quiet), sound(1, talking), sound(2, quiet)]);
      feed(even, bytes);
      feed(odd, bytes, chunk: 777);
      expect(odd.phrase(), even.phrase());
    });
  });

  group('OfflineSpeechListener', () {
    late FakeMicrophone mic;
    late int loads;
    late Future<Recognize> Function() loadModel;
    late OfflineSpeechListener listener;

    setUp(() {
      mic = FakeMicrophone();
      loads = 0;
      loadModel = () async => (_) async => 'one forty';
      listener = OfflineSpeechListener(
        microphone: mic,
        loadModel: () {
          loads++;
          return loadModel();
        },
      );
    });

    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));
    Matcher failed(SpeechProblem problem) =>
        isA<SpeechFailed>().having((o) => o.problem, 'problem', problem);

    test('returns the words, closes the microphone and keeps the model', () async {
      var processing = 0;
      for (var i = 0; i < 2; i++) {
        final outcome = listener.listen(onWords: (_) {}, onProcessing: () => processing++);
        await settle();
        mic.play(join([sound(1, quiet), sound(1, talking), sound(2, quiet)]));
        expect(((await outcome) as SpeechHeard).guesses, ['one forty']);
        expect(mic.open, 0);
      }
      expect(processing, 2);
      expect(loads, 1);
    });

    test('gives up after a long quiet', () async {
      final outcome = listener.listen(onWords: (_) {});
      await settle();
      mic.play(sound(9, quiet));
      expect(await outcome, failed(SpeechProblem.nothingHeard));
      expect(mic.open, 0);
    });

    test('Done talking ends it while others keep talking', () async {
      final outcome = listener.listen(onWords: (_) {});
      await settle();
      mic.play(join([sound(0.5, quiet), sound(2, talking)]));
      await settle();
      listener.finish();
      expect(await outcome, isA<SpeechHeard>());
    });

    test('cancelling at any moment closes the microphone', () async {
      for (final wait in [Duration.zero, const Duration(milliseconds: 20)]) {
        final outcome = listener.listen(onWords: (_) {});
        await Future<void>.delayed(wait);
        await listener.cancel();
        expect(await outcome, failed(SpeechProblem.nothingHeard));
        await settle();
        expect(mic.open, 0);
      }
    });

    test('says when the microphone isn\'t allowed', () async {
      mic.allowed = false;
      expect(await listener.listen(onWords: (_) {}), failed(SpeechProblem.noPermission));
    });

    test('recovers after the model fails to load', () async {
      final good = loadModel;
      loadModel = () async => throw StateError('no space');
      for (final expected in [failed(SpeechProblem.unavailable), isA<SpeechHeard>()]) {
        final outcome = listener.listen(onWords: (_) {});
        await settle();
        mic.play(join([sound(1, quiet), sound(1, talking), sound(2, quiet)]));
        expect(await outcome, expected);
        expect(mic.open, 0);
        loadModel = good;
      }
    });
  });
}
