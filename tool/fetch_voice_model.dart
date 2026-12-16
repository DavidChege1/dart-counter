// Downloads the offline speech model into assets/voice. Run from the project folder:
//   dart run tool/fetch_voice_model.dart
import 'dart:io';

import 'package:crypto/crypto.dart';

const _name = 'sherpa-onnx-nemo-parakeet_tdt_transducer_110m-en-36000-int8';
const _url = 'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/$_name.tar.bz2';
const _archiveHash = 'f628312e9fdf8686374cb01a69425c41732529d540860311f16f37cbc32cfe9b';
const _files = ['encoder.int8.onnx', 'decoder.int8.onnx', 'joiner.int8.onnx', 'tokens.txt'];

Future<void> main() async {
  final target = Directory('assets/voice');
  if (!target.existsSync()) {
    stderr.writeln('Run this from the project folder.');
    exit(1);
  }
  final temp = await Directory.systemTemp.createTemp('voice_model');
  try {
    final archive = File('${temp.path}/model.tar.bz2');
    stdout.writeln('Downloading 108 MB from $_url');
    final client = HttpClient();
    final response = await (await client.getUrl(Uri.parse(_url))).close();
    if (response.statusCode != 200) throw HttpException('Got HTTP ${response.statusCode}');
    await response.pipe(archive.openWrite());
    client.close();

    final hash = (await sha256.bind(archive.openRead()).first).toString();
    if (hash != _archiveHash) throw StateError('The download is damaged or has changed: $hash');

    // Run inside the folder, because some versions of tar read "C:" as a host.
    final tar = await Process.run('tar', ['-xjf', 'model.tar.bz2'], workingDirectory: temp.path);
    if (tar.exitCode != 0) throw StateError('Could not unpack the model: ${tar.stderr}');
    for (final file in _files) {
      await File('${temp.path}/$_name/$file').copy('${target.path}/$file');
    }
    stdout.writeln('Done. The offline option is in the next build.');
  } finally {
    await temp.delete(recursive: true);
  }
}
