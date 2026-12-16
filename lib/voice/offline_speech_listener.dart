import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import 'phrase_detector.dart';
import 'score_recognizer.dart';
import 'speech_listener.dart';
import 'voice_model.dart';

/// Where the sound comes from. An interface so tests can play recordings.
abstract class Microphone {
  Future<bool> hasPermission();

  /// Sound as 16-bit, 16 kHz mono.
  Future<Stream<Uint8List>> start();
  Future<void> stop();
}

class PhoneMicrophone implements Microphone {
  final _recorder = AudioRecorder();

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<Stream<Uint8List>> start() => _recorder.startStream(
    const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: PhraseDetector.sampleRate,
      numChannels: 1,
      androidConfig: AndroidRecordConfig(
        audioSource: AndroidAudioSource.voiceRecognition,
        // Saves asking for Bluetooth permission as well as the microphone.
        manageBluetooth: false,
      ),
    ),
  );

  @override
  Future<void> stop() => _recorder.cancel();
}

typedef Recognize = Future<String> Function(Float32List audio);

/// Understands speech with a model inside the app, so it needs no internet
/// and the sound never leaves the phone.
class OfflineSpeechListener implements SpeechListener {
  static const _longestWait = 8.0;
  static const _longestPhrase = 12.0;

  final Microphone _microphone;
  final Future<Recognize> Function() _loadModel;
  Future<Recognize>? _model;
  _Attempt? _current;

  OfflineSpeechListener({Microphone? microphone, Future<Recognize> Function()? loadModel})
    : _microphone = microphone ?? PhoneMicrophone(),
      _loadModel = loadModel ?? _loadBundledModel;

  static Future<Recognize> _loadBundledModel() async =>
      (await ScoreRecognizer.start(await VoiceModel.install())).recognize;

  /// Loads the model ahead of time, so the first score isn't kept waiting.
  Future<void> prepare() async {
    try {
      await _recognizer();
    } catch (e) {
      debugPrint('Offline voice is not ready: $e');
    }
  }

  Future<Recognize> _recognizer() async {
    try {
      return await (_model ??= _loadModel());
    } catch (_) {
      _model = null; // Try afresh next time.
      rethrow;
    }
  }

  @override
  Future<SpeechOutcome> listen({
    required void Function(String words) onWords,
    void Function()? onProcessing,
  }) async {
    await cancel();
    final attempt = _current = _Attempt();
    _run(attempt, onProcessing).catchError((Object e) {
      debugPrint('Offline listening failed: $e');
      return _end(attempt, const SpeechFailed(SpeechProblem.unavailable));
    });
    return attempt.outcome.future;
  }

  Future<void> _run(_Attempt attempt, void Function()? onProcessing) async {
    if (!await _microphone.hasPermission()) {
      return _end(attempt, const SpeechFailed(SpeechProblem.noPermission));
    }
    if (attempt.isOver) return;
    // Both at once: a first load takes a few seconds, and the player is
    // already talking.
    final model = _recognizer()..ignore();
    final sound = await _microphone.start();
    // Cancelled while the microphone was opening, so it opened too late to be
    // closed by that.
    if (attempt.isOver) return _microphone.stop();

    final detector = attempt.detector;
    attempt.sound = sound.listen(
      (bytes) {
        if (attempt.heard.isCompleted) return;
        final state = detector.add(bytes);
        if (state == PhraseState.finished ||
            detector.seconds >= _longestPhrase ||
            state == PhraseState.waiting && detector.seconds >= _longestWait) {
          attempt.heard.complete();
        }
      },
      onError: (Object e) {
        if (!attempt.heard.isCompleted) attempt.heard.completeError(e);
      },
      onDone: () {
        if (!attempt.heard.isCompleted) attempt.heard.complete();
      },
    );
    await attempt.heard.future;
    await _closeMicrophone(attempt);
    if (attempt.isOver) return;
    // Someone who taps "Done talking" did speak, even if it was hard to tell.
    if (!detector.heardSpeech && !attempt.finishedByHand) {
      return _end(attempt, const SpeechFailed(SpeechProblem.nothingHeard));
    }

    onProcessing?.call();
    final String words;
    try {
      words = await (await model)(detector.phrase());
    } catch (_) {
      _model = null; // Load it afresh next time.
      rethrow;
    }
    await _end(
      attempt,
      words.isEmpty ? const SpeechFailed(SpeechProblem.nothingHeard) : SpeechHeard([words]),
    );
  }

  @override
  Future<void> finish() async {
    final attempt = _current;
    if (attempt == null || attempt.heard.isCompleted) return;
    attempt.finishedByHand = true;
    attempt.heard.complete();
  }

  @override
  Future<void> cancel() async {
    final attempt = _current;
    if (attempt == null) return;
    await _end(attempt, const SpeechFailed(SpeechProblem.nothingHeard));
  }

  Future<void> _end(_Attempt attempt, SpeechOutcome outcome) async {
    if (attempt.isOver) return;
    if (_current == attempt) _current = null;
    attempt.outcome.complete(outcome);
    if (!attempt.heard.isCompleted) attempt.heard.complete();
    await _closeMicrophone(attempt);
  }

  Future<void> _closeMicrophone(_Attempt attempt) async {
    if (attempt.closed) return;
    attempt.closed = true;
    await attempt.sound?.cancel();
    await _microphone.stop();
  }
}

class _Attempt {
  final outcome = Completer<SpeechOutcome>();

  /// Completes when there is nothing more to listen for.
  final heard = Completer<void>();
  final detector = PhraseDetector();
  StreamSubscription<Uint8List>? sound;
  bool closed = false;
  bool finishedByHand = false;

  bool get isOver => outcome.isCompleted;
}
