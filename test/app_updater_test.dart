import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dart_counter/update/app_updater.dart';
import 'package:dart_counter/update/release.dart';
import 'package:flutter_test/flutter_test.dart';

final _apk = [for (var i = 0; i < 300000; i++) (i * 7) % 256];

/// Stands in for GitHub.
class _Server {
  final HttpServer _http;
  String tag = 'v1.5.0';
  List<int> served = _apk;
  String digest = 'sha256:${sha256.convert(_apk)}';
  int checks = 0;
  final ranges = <String?>[];

  /// Breaks the connection after this many bytes.
  int? dropAfter;

  /// Sends half the file, then waits for this.
  Completer<void>? pause;

  _Server._(this._http) {
    _http.listen((request) => _answer(request).catchError((_) {}));
  }

  static Future<_Server> start() async => _Server._(await HttpServer.bind('127.0.0.1', 0));

  Uri get latest => Uri.parse('http://127.0.0.1:${_http.port}/latest');
  Future<void> stop() => _http.close(force: true);

  Future<void> _answer(HttpRequest request) async {
    final response = request.response;
    if (request.uri.path == '/latest') {
      checks++;
      response.write(
        jsonEncode({
          'tag_name': tag,
          'draft': false,
          'prerelease': false,
          'assets': [
            {
              'name': 'app.apk',
              'browser_download_url': '${latest.resolve('/app.apk')}',
              'size': _apk.length,
              'digest': digest,
            },
          ],
        }),
      );
      return response.close();
    }
    final range = request.headers.value('range');
    ranges.add(range);
    final from = range == null ? 0 : int.parse(range.split('=')[1].replaceAll('-', ''));
    if (from > 0) response.statusCode = HttpStatus.partialContent;
    final body = served.sublist(from);
    if (dropAfter != null) {
      final socket = await response.detachSocket(writeHeaders: false);
      socket.write('HTTP/1.1 200 OK\r\ncontent-length: ${body.length}\r\n\r\n');
      socket.add(body.sublist(0, dropAfter));
      await socket.flush();
      return socket.close();
    }
    response.contentLength = body.length;
    if (pause != null) {
      response.add(body.sublist(0, body.length ~/ 2));
      await response.flush();
      await pause!.future;
      response.add(body.sublist(body.length ~/ 2));
    } else {
      response.add(body);
    }
    await response.close();
  }
}

void main() {
  late _Server server;
  late Directory folder;
  late List<File> opened;

  AppUpdater updater({String installed = '1.4.2'}) => AppUpdater(
    source: server.latest,
    installedVersion: () async => installed,
    folder: () async => folder,
    openInstaller: (apk) async => opened.add(apk),
  );

  setUp(() async {
    server = await _Server.start();
    folder = Directory.systemTemp.createTempSync('updates');
    opened = [];
  });
  tearDown(() async {
    server.pause?.complete();
    await server.stop();
    folder.deleteSync(recursive: true);
  });

  test('versions compare as numbers', () {
    Release release(String v) => Release(version: v, apk: Uri(), size: 1, sha256: '');
    expect(release('1.10.0').isNewerThan('1.9.9'), isTrue);
    expect(release('2.0.0').isNewerThan('1.9.9'), isTrue);
    expect(release('1.4.2').isNewerThan('1.4.2'), isFalse);
    expect(release('1.1.0').isNewerThan('1.4.2'), isFalse);
  });

  test('releases that can\'t be checked are ignored', () {
    final good = {
      'tag_name': 'v1.5.0',
      'assets': [
        {'name': 'a.apk', 'browser_download_url': 'https://x/a.apk', 'size': 1, 'digest': 'sha256:AB'},
      ],
    };
    expect(Release.fromGitHub(good)!.sha256, 'ab');
    expect(Release.fromGitHub({...good, 'prerelease': true}), isNull);
    expect(Release.fromGitHub({...good, 'tag_name': 'nightly'}), isNull);
    expect(Release.fromGitHub({...good, 'assets': <Map<String, dynamic>>[]}), isNull);
    final noDigest = {'name': 'a.apk', 'browser_download_url': 'https://x/a.apk', 'size': 1};
    expect(Release.fromGitHub({...good, 'assets': [noDigest]}), isNull);
  });

  test('says nothing when this is the newest version', () async {
    final app = updater(installed: '1.5.0');
    await app.check();
    expect(app.status, UpdateStatus.none);
  });

  test('says nothing without internet, and looks again next time', () async {
    final app = updater();
    final port = server.latest.port;
    await server.stop();
    await app.check();
    expect(app.status, UpdateStatus.none);
    server = _Server._(await HttpServer.bind('127.0.0.1', port));
    await app.check();
    expect(app.status, UpdateStatus.available);
  });

  test('downloads a newer version and opens the installer', () async {
    final app = updater();
    await app.check();
    expect((app.status, app.release!.version), (UpdateStatus.available, '1.5.0'));
    await app.download();
    expect(app.status, UpdateStatus.ready);
    expect(app.progress, 1);
    expect(await opened.single.readAsBytes(), _apk);
  });

  test('never installs a file that was tampered with', () async {
    server.served = [..._apk]..[1000] ^= 1;
    final app = updater();
    await app.check();
    await app.download();
    expect(app.status, UpdateStatus.failed);
    expect(opened, isEmpty);
    expect(folder.listSync(), isEmpty);
  });

  test('carries on after the connection drops', () async {
    final app = updater();
    await app.check();
    server.dropAfter = 100000;
    await app.download();
    expect(app.status, UpdateStatus.failed);
    expect(opened, isEmpty);
    server.dropAfter = null;
    await app.download();
    expect(app.status, UpdateStatus.ready);
    expect(server.ranges, [null, 'bytes=100000-']);
    expect(await opened.single.readAsBytes(), _apk);
  });

  test('cancelling stops the download and offers it again', () async {
    server.pause = Completer();
    final app = updater();
    await app.check();
    final done = app.download();
    while (app.progress == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    app.cancel();
    await done;
    expect(app.status, UpdateStatus.available);
    expect(opened, isEmpty);
  });

  test('a finished download isn\'t fetched twice, and old ones are removed', () async {
    File('${folder.path}/dart-counter-1.4.9.apk').writeAsStringSync('old');
    final first = updater();
    await first.check();
    await first.download();
    expect(folder.listSync().length, 1);

    final reopened = updater();
    await reopened.check();
    await reopened.download();
    expect(reopened.status, UpdateStatus.ready);
    expect(server.ranges.length, 1);

    await updater(installed: '1.5.0').check();
    expect(folder.listSync(), isEmpty);
  });

  test('doesn\'t ask GitHub every time the app is opened', () async {
    final app = updater();
    await app.check();
    app.later();
    await app.check();
    expect((server.checks, app.status), (1, UpdateStatus.none));
  });
}
