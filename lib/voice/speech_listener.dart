import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// What came of one attempt at listening.
sealed class SpeechOutcome {
  const SpeechOutcome();
}

/// The phone's guesses at what was said, best first.
class SpeechHeard extends SpeechOutcome {
  final List<String> guesses;
  const SpeechHeard(this.guesses);
}

enum SpeechProblem { nothingHeard, noPermission, noInternet, unavailable }

class SpeechFailed extends SpeechOutcome {
  final SpeechProblem problem;
  const SpeechFailed(this.problem);
}

/// Listens for one short phrase at a time. An interface so the screens can be
/// tested without a microphone, and so the recognizer can be swapped later.
abstract class SpeechListener {
  /// Does any slow loading ahead of time. False if it can't work here.
  Future<bool> prepare();

  /// Asks for the microphone if needed, then listens until the speaker
  /// pauses. [onWords] gets the words so far, to show them live, and
  /// [onProcessing] is called if working out the words takes a moment more.
  Future<SpeechOutcome> listen({
    required void Function(String words) onWords,
    void Function()? onProcessing,
  });

  /// Stops waiting for a pause and uses what has been said so far. Helps when
  /// other people are talking.
  Future<void> finish();

  /// Stops straight away. Any [listen] still running ends with nothing heard.
  Future<void> cancel();
}

/// Uses the speech recognizer built into the phone.
class PhoneSpeechListener implements SpeechListener {
  final _speech = SpeechToText();
  Completer<SpeechOutcome>? _current;
  List<String> _latest = const [];
  bool _ready = false;

  /// Whether the microphone has opened for the current attempt. Until then, a
  /// "done" signal belongs to the attempt before it.
  bool _started = false;

  /// Runs from the last new word. The package's own pause timer runs from the
  /// moment the microphone opens, which cuts off anyone still adding up.
  Timer? _silence;
  String? _english;

  /// Nothing to load. Asking for the microphone waits until it's needed.
  @override
  Future<bool> prepare() async => true;

  @override
  Future<SpeechOutcome> listen({
    required void Function(String words) onWords,
    void Function()? onProcessing,
  }) async {
    await cancel();
    final attempt = _current = Completer<SpeechOutcome>();
    _latest = const [];
    _started = false;
    try {
      if (!await _prepare()) {
        _finish(
          SpeechFailed(
            await _speech.hasPermission
                ? SpeechProblem.unavailable
                : SpeechProblem.noPermission,
          ),
        );
        return await attempt.future;
      }
      // Cancelled while the permission question was still open.
      if (attempt.isCompleted) return await attempt.future;
      await _speech.listen(
        onResult: (result) {
          if (_current != attempt) return;
          final changed = _latest.isEmpty || _latest.first != result.recognizedWords;
          _latest = [for (final guess in result.alternates) guess.recognizedWords];
          if (result.finalResult) return _finishWithLatest();
          if (result.recognizedWords.isEmpty || !changed) return;
          onWords(result.recognizedWords);
          _silence?.cancel();
          _silence = Timer(const Duration(seconds: 2), () {
            _finishWithLatest();
            _speech.cancel();
          });
        },
        listenOptions: SpeechListenOptions(
          localeId: _english,
          listenFor: const Duration(seconds: 12),
          cancelOnError: true,
          contextualPhrases: const [
            'plus', 'double', 'triple', 'treble', 'bull', 'miss', 'bust', 'undo',
            'one forty', 'one eighty',
          ],
        ),
      );
    } catch (e) {
      debugPrint('Listening failed: $e');
      if (_current == attempt) _finish(const SpeechFailed(SpeechProblem.unavailable));
    }
    return attempt.future;
  }

  @override
  Future<void> finish() async {
    if (_current == null || !_ready) return;
    // With nothing heard yet, the phone may still have words on the way.
    if (_latest.isEmpty) return _speech.stop();
    _finishWithLatest();
    await _speech.cancel();
  }

  @override
  Future<void> cancel() async {
    if (_current == null) return;
    _finish(const SpeechFailed(SpeechProblem.nothingHeard));
    if (_ready) await _speech.cancel();
  }

  Future<bool> _prepare() async {
    if (_ready) return true;
    _ready = await _speech.initialize(
      onStatus: _onStatus,
      onError: _onError,
      // Saves asking for Bluetooth permission as well as the microphone.
      options: [SpeechToText.androidNoBluetooth],
    );
    if (_ready) _english = await _findEnglish();
    return _ready;
  }

  /// Scores are understood in English only, so ask for English even when the
  /// phone is set to another language. The phone's own accent comes first.
  Future<String?> _findEnglish() async {
    bool isEnglish(String? id) => id != null && id.toLowerCase().startsWith('en');
    try {
      final system = (await _speech.systemLocale())?.localeId;
      if (isEnglish(system)) return system;
      for (final locale in await _speech.locales()) {
        if (isEnglish(locale.localeId)) return locale.localeId;
      }
    } catch (e) {
      debugPrint('Could not list speech languages: $e');
    }
    return 'en_US';
  }

  void _onStatus(String status) {
    if (status == SpeechToText.listeningStatus) _started = true;
    if (status != SpeechToText.doneStatus || !_started) return;
    if (_latest.isNotEmpty) return _finishWithLatest();
    // On a slow connection the microphone closes before the words arrive.
    _silence?.cancel();
    _silence = Timer(const Duration(seconds: 2), _finishWithLatest);
  }

  void _onError(SpeechRecognitionError error) {
    // Some phones report an error after already hearing the phrase.
    if (_latest.isNotEmpty) return _finishWithLatest();
    _finish(
      SpeechFailed(switch (error.errorMsg) {
        'error_no_match' || 'error_speech_timeout' => SpeechProblem.nothingHeard,
        'error_permission' => SpeechProblem.noPermission,
        'error_network' || 'error_network_timeout' => SpeechProblem.noInternet,
        _ => SpeechProblem.unavailable,
      }),
    );
  }

  void _finishWithLatest() => _finish(
    _latest.isEmpty
        ? const SpeechFailed(SpeechProblem.nothingHeard)
        : SpeechHeard(_latest),
  );

  void _finish(SpeechOutcome outcome) {
    _silence?.cancel();
    final current = _current;
    _current = null;
    if (current != null && !current.isCompleted) current.complete(outcome);
  }
}
