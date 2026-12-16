// Puts the files to attach to a GitHub release in one folder:
//   dart run tool/prepare_release.dart <folder>
// Run it straight after building the app. See "Releasing an update" in README.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dart_counter/update/release.dart';

Future<void> main(List<String> args) async {
  if (args.length != 1) {
    stderr.writeln('Usage: dart run tool/prepare_release.dart <folder>');
    exit(64);
  }
  final version = RegExp(
    r'^version: (\d+\.\d+\.\d+)\+\d+',
    multiLine: true,
  ).firstMatch(File('pubspec.yaml').readAsStringSync())![1]!;
  final built = File('build/app/outputs/flutter-apk/app-release.apk');
  final folder = await Directory(args.single).create(recursive: true);
  final apk = await built.copy('${folder.path}/dart-counter-$version.apk');
  final release = Release(
    version: version,
    apk: apk.uri.pathSegments.last,
    size: await apk.length(),
    sha256: '${await sha256.bind(apk.openRead()).first}',
  );
  File('${folder.path}/update.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(release.toJson())}\n',
  );
  stdout.writeln('Attach both files in ${folder.path} to release v$version');
}
