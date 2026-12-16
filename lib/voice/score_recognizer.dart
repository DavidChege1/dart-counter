import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart';

import 'voice_model.dart';

/// Turns recorded speech into words on the phone itself, with no internet.
/// Runs in its own isolate so the screen stays responsive.
class ScoreRecognizer {
  final SendPort _worker;
  final Isolate _isolate;

  ScoreRecognizer._(this._worker, this._isolate);

  /// Loads the model, which takes a moment. [library] is only for tests, where
  /// the native library isn't bundled.
  static Future<ScoreRecognizer> start(VoiceModel model, {String? library}) async {
    final ready = ReceivePort();
    final isolate = await Isolate.spawn(
      _work,
      (ready.sendPort, model.folder, library),
      onError: ready.sendPort,
      onExit: ready.sendPort,
    );
    final first = await ready.first;
    if (first is! SendPort) throw StateError('Speech model failed to load: $first');
    return ScoreRecognizer._(first, isolate);
  }

  /// [audio] is 16 kHz mono, from -1 to 1. Empty if no words were found.
  Future<String> recognize(Float32List audio) async {
    final reply = ReceivePort();
    _worker.send((reply.sendPort, TransferableTypedData.fromList([audio])));
    final result = await reply.first.timeout(const Duration(seconds: 20));
    if (result is String) return result;
    throw StateError('Speech model failed: $result');
  }

  void dispose() => _isolate.kill();

  static void _work((SendPort, String, String?) setup) {
    final (ready, folder, library) = setup;
    initBindings(library);
    final model = VoiceModel(folder);
    final recognizer = OfflineRecognizer(
      OfflineRecognizerConfig(
        model: OfflineModelConfig(
          transducer: OfflineTransducerModelConfig(
            encoder: model.encoder,
            decoder: model.decoder,
            joiner: model.joiner,
          ),
          tokens: model.tokens,
          modelType: 'nemo_transducer',
          modelingUnit: 'bpe',
          bpeVocab: model.vocabulary,
          numThreads: max(1, min(4, Platform.numberOfProcessors ~/ 2)),
          debug: false,
        ),
        decodingMethod: 'modified_beam_search',
        hotwordsFile: model.hints,
        hotwordsScore: 1.5,
      ),
    );

    final requests = ReceivePort();
    ready.send(requests.sendPort);
    requests.listen((message) {
      final (reply, audio) = message as (SendPort, TransferableTypedData);
      try {
        final stream = recognizer.createStream();
        stream.acceptWaveform(
          samples: audio.materialize().asFloat32List(),
          sampleRate: 16000,
        );
        recognizer.decode(stream);
        final text = recognizer.getResult(stream).text.trim();
        stream.free();
        reply.send(text);
      } catch (e) {
        reply.send([e.toString()]);
      }
    });
  }
}
