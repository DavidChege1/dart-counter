import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'release.dart';

enum UpdateStatus { none, available, downloading, ready, failed }

/// Finds a newer version on GitHub, downloads it and hands it to Android's
/// installer. Android itself only accepts it if it's signed with the same key
/// as this app.
class AppUpdater extends ChangeNotifier {
  // Plain file downloads. GitHub's API allows so few requests per internet
  // address that phones sharing one, as many networks do, get turned away.
  static final _github = Uri.https('github.com', '/DavidChege1/dart-counter/releases/');
  static const _installer = MethodChannel('dart_counter/update');
  static const _checkEvery = Duration(hours: 6);
  static const _patience = Duration(seconds: 30);

  final Uri _releases;
  final Future<String> Function() _installedVersion;
  final Future<Directory> Function() _folder;
  final Future<void> Function(File apk) _openInstaller;

  UpdateStatus _status = UpdateStatus.none;
  Release? _release;
  double _progress = 0;
  File? _apk;
  DateTime? _checked;
  HttpClient? _downloading;

  AppUpdater({
    Uri? releases,
    Future<String> Function()? installedVersion,
    Future<Directory> Function()? folder,
    Future<void> Function(File apk)? openInstaller,
  }) : _releases = releases ?? _github,
       _installedVersion = installedVersion ?? _versionOfThisApp,
       _folder = folder ?? _cacheFolder,
       _openInstaller = openInstaller ?? _androidInstaller;

  UpdateStatus get status => _status;
  Release? get release => _release;

  /// From 0 to 1 while downloading.
  double get progress => _progress;

  static Future<String> _versionOfThisApp() async => (await PackageInfo.fromPlatform()).version;

  /// Must match `res/xml/update_paths.xml`.
  static Future<Directory> _cacheFolder() async =>
      Directory('${(await getTemporaryDirectory()).path}/updates');

  static Future<void> _androidInstaller(File apk) =>
      _installer.invokeMethod('install', {'path': apk.path});

  /// Safe to call often: it only asks every few hours, and says nothing when
  /// there's no internet.
  Future<void> check() async {
    final now = DateTime.now();
    if (_status == UpdateStatus.downloading || _status == UpdateStatus.ready) return;
    if (_checked != null && now.difference(_checked!) < _checkEvery) return;
    _checked = now;
    final client = HttpClient()..connectionTimeout = _patience;
    try {
      final request = await client.getUrl(_releases.resolve('latest/download/update.json'));
      final response = await request.close().timeout(_patience);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('status ${response.statusCode}');
      }
      final body = await response.transform(utf8.decoder).join().timeout(_patience);
      final found = Release.fromJson(jsonDecode(body) as Map<String, dynamic>);
      final newer = found.isNewerThan(await _installedVersion());
      await _tidy(keep: newer ? found : null);
      _release = newer ? found : null;
      _set(newer ? UpdateStatus.available : UpdateStatus.none);
    } catch (e) {
      debugPrint('Could not check for updates: $e');
      _checked = null;
    } finally {
      client.close(force: true);
    }
  }

  /// Hides the update until the app next looks for one.
  void later() => _set(UpdateStatus.none);

  Future<void> download() async {
    final release = _release;
    if (release == null || _status == UpdateStatus.downloading) return;
    final client = _downloading = HttpClient()..connectionTimeout = _patience;
    _progress = 0;
    _set(UpdateStatus.downloading);
    try {
      final folder = await (await _folder()).create(recursive: true);
      final apk = File('${folder.path}/${_fileName(release)}');
      if (!await apk.exists() || await apk.length() != release.size) {
        await _fetch(client, release, apk);
      }
      if (!await _matches(apk, release)) {
        await apk.delete();
        throw const FormatException('the file is not the one that was published');
      }
      if (_downloading != client) return;
      _downloading = null;
      _apk = apk;
      _set(UpdateStatus.ready);
    } catch (e) {
      // Cancelled, so the button is already back.
      if (_downloading != client) return;
      _downloading = null;
      debugPrint('Update failed: $e');
      _set(UpdateStatus.failed);
      return;
    } finally {
      client.close(force: true);
    }
    await install();
  }

  /// Carries on from where an interrupted download stopped.
  Future<void> _fetch(HttpClient client, Release release, File apk) async {
    var done = await apk.exists() ? await apk.length() : 0;
    if (done > release.size) done = 0;
    final request = await client.getUrl(
      _releases.resolve('download/v${release.version}/${release.apk}'),
    );
    if (done > 0) request.headers.set(HttpHeaders.rangeHeader, 'bytes=$done-');
    final response = await request.close().timeout(_patience);
    if (response.statusCode == HttpStatus.ok) {
      done = 0;
    } else if (response.statusCode != HttpStatus.partialContent) {
      throw HttpException('status ${response.statusCode}');
    }
    final file = await apk.open(mode: done > 0 ? FileMode.append : FileMode.write);
    try {
      await for (final bytes in response.timeout(_patience)) {
        await file.writeFrom(bytes);
        done += bytes.length;
        if (done > release.size) throw const FormatException('the file is too big');
        final progress = done / release.size;
        if (progress - _progress >= 0.01 || done == release.size) {
          _progress = progress;
          notifyListeners();
        }
      }
    } finally {
      await file.close();
    }
  }

  static Future<bool> _matches(File file, Release release) async {
    if (await file.length() != release.size) return false;
    final path = file.path;
    // On its own thread, since it reads the whole app.
    final digest = await Isolate.run(() async => '${await sha256.bind(File(path).openRead()).first}');
    return digest == release.sha256;
  }

  void cancel() {
    final client = _downloading;
    if (client == null) return;
    _downloading = null;
    client.close(force: true);
    _set(UpdateStatus.available);
  }

  /// Opens Android's installer, which asks before it changes anything.
  Future<void> install() async {
    final apk = _apk;
    if (apk == null) return;
    try {
      if (!await apk.exists()) throw const FileSystemException('the download is gone');
      await _openInstaller(apk);
    } catch (e) {
      debugPrint('Could not open the installer: $e');
      _apk = null;
      _set(UpdateStatus.failed);
    }
  }

  static String _fileName(Release release) => 'dart-counter-${release.version}.apk';

  /// Old downloads are big, so they go once they're installed or replaced.
  Future<void> _tidy({Release? keep}) async {
    final folder = await _folder();
    if (!await folder.exists()) return;
    await for (final file in folder.list()) {
      if (keep == null || !file.path.endsWith(_fileName(keep))) await file.delete();
    }
  }

  void _set(UpdateStatus status) {
    _status = status;
    notifyListeners();
  }
}
