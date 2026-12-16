import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Where the speech model's files are on this phone.
class VoiceModel {
  static const _assets = 'assets/voice';
  static const _encoder = 'encoder.int8.onnx';
  static const _decoder = 'decoder.int8.onnx';
  static const _joiner = 'joiner.int8.onnx';
  static const _tokens = 'tokens.txt';
  static const _bundled = [_encoder, _decoder, _joiner, _tokens];
  static const _vocabulary = 'vocabulary.txt';
  static const _hints = 'hints.txt';

  /// Words the model should lean towards when a sound is unclear.
  static const _hintWords = [
    'undo', 'bust', 'bull', 'outer bull', 'treble', 'triple', 'double', 'miss',
  ];

  final String folder;
  const VoiceModel(this.folder);

  String get encoder => '$folder/$_encoder';
  String get decoder => '$folder/$_decoder';
  String get joiner => '$folder/$_joiner';
  String get tokens => '$folder/$_tokens';
  String get vocabulary => '$folder/$_vocabulary';
  String get hints => '$folder/$_hints';

  /// Whether this build of the app came with the model. See README.
  static Future<bool> isBundled() async {
    final assets = (await AssetManifest.loadFromAssetBundle(rootBundle)).listAssets();
    return _bundled.every((name) => assets.contains('$_assets/$name'));
  }

  /// Copies the model out of the app the first time, because the recognizer
  /// can only read ordinary files.
  static Future<VoiceModel> install() async {
    final support = await getApplicationSupportDirectory();
    final model = VoiceModel('${support.path}/voice-parakeet-110m-1');
    await Directory(model.folder).create(recursive: true);
    for (final name in _bundled) {
      if (await File('${model.folder}/$name').exists()) continue;
      final data = await rootBundle.load('$_assets/$name');
      await _write(
        '${model.folder}/$name',
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    }
    await model.writeHints();
    return model;
  }

  /// Writes the hint words, and the vocabulary that spells them in the pieces
  /// the model knows.
  Future<void> writeHints() async {
    final vocabulary = StringBuffer();
    for (final line in await File(tokens).readAsLines()) {
      final space = line.lastIndexOf(' ');
      if (space <= 0 || line.startsWith('<blk>')) continue;
      vocabulary.write('${line.substring(0, space)}\t-${line.substring(space + 1)}\n');
    }
    await _write(this.vocabulary, utf8.encode(vocabulary.toString()));
    final hints = [
      ..._hintWords,
      for (final word in _hintWords) word[0].toUpperCase() + word.substring(1),
    ];
    await _write(this.hints, utf8.encode('${hints.join('\n')}\n'));
  }

  /// Renames into place at the end, so a half-written file is never used.
  static Future<void> _write(String path, List<int> bytes) async {
    final part = File('$path.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(path);
  }
}
