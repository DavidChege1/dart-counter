import 'dart:async';

import 'package:flutter/foundation.dart';

import '../cloud/cloud_history.dart';
import '../cloud/family_code.dart';
import '../models/game_record.dart';
import 'history_repository.dart';

/// A problem joining or creating a family, worded for the user.
class FamilyException implements Exception {
  final String message;
  const FamilyException(this.message);
}

/// The game history as the app sees it: this phone's games, kept in step with
/// the family's shared history once the phone has joined one.
class HistoryStore extends ChangeNotifier {
  final HistoryRepository _repo;
  final Future<CloudHistory?> Function() _connectCloud;
  final Duration _timeout;

  CloudHistory? _cloud;
  StreamSubscription<CloudSnapshot>? _watch;
  final Set<String> _uploading = {};
  bool _disposed = false;

  HistoryStore({
    HistoryRepository? repository,
    Future<CloudHistory?> Function()? connectCloud,
    Duration timeout = const Duration(seconds: 15),
  }) : _repo = repository ?? HistoryRepository(),
       _connectCloud = connectCloud ?? (() async => null),
       _timeout = timeout {
    ready = _start();
  }

  /// Completes once saved games are loaded and the cloud has been set up.
  late final Future<void> ready;

  bool _loaded = false;
  List<GameRecord> _games = const [];
  String? _familyCode;
  int _pendingCount = 0;
  bool _online = false;

  bool get isLoaded => _loaded;

  /// Oldest first.
  List<GameRecord> get games => _games;

  /// False when this build has no cloud, so there is no family to join.
  bool get cloudAvailable => _cloud != null;
  String? get familyCode => _familyCode;

  /// Games not yet confirmed as saved in the family history.
  int get pendingCount => _pendingCount;
  bool get isOnline => _online;

  Future<void> _start() async {
    _familyCode = await _repo.loadFamilyCode();
    await _refresh();
    _cloud = await _connectCloud();
    if (_disposed) return;
    _startWatching();
    _notify();
  }

  Future<void> add(GameRecord game) async {
    await _repo.add(game);
    await _refresh();
    unawaited(_upload());
  }

  Future<void> delete(String id) async {
    await _repo.delete(id);
    await _refresh();
    unawaited(_upload());
  }

  Future<void> createFamily() async {
    final code = FamilyCode.generate();
    await _reach((cloud) => cloud.createFamily(code));
    await _enterFamily(code);
  }

  Future<void> joinFamily(String input) async {
    final code = FamilyCode.parse(input);
    if (code == null) {
      throw const FamilyException('That isn\'t a family code. It has 16 letters and numbers.');
    }
    if (!await _reach((cloud) => cloud.familyExists(code))) {
      throw const FamilyException('No family has that code. Check it and try again.');
    }
    await _enterFamily(code);
  }

  /// Stops syncing. Games stay on this phone and in the family history.
  Future<void> leaveFamily() async {
    await _watch?.cancel();
    _watch = null;
    _online = false;
    _uploading.clear();
    _familyCode = null;
    await _repo.saveFamilyCode(null);
    _notify();
  }

  Future<T> _reach<T>(Future<T> Function(CloudHistory cloud) request) async {
    final cloud = _cloud;
    if (cloud == null) throw const FamilyException('Family sharing isn\'t set up in this app.');
    try {
      return await request(cloud).timeout(_timeout);
    } catch (e) {
      debugPrint('Family request failed: $e');
      throw const FamilyException('Couldn\'t reach the family history. Check your internet and try again.');
    }
  }

  Future<void> _enterFamily(String code) async {
    await _repo.markAllPending();
    await _repo.saveFamilyCode(code);
    _familyCode = code;
    await _refresh();
    _startWatching();
  }

  void _startWatching() {
    final cloud = _cloud;
    final code = _familyCode;
    if (cloud == null || code == null) return;
    _watch?.cancel();
    _watch = cloud.watch(code).listen(
      (snapshot) async {
        await _repo.mergeCloud(snapshot.games);
        if (_disposed || _familyCode != code) return;
        _online = snapshot.online;
        await _refresh();
        unawaited(_upload());
      },
      onError: (Object e) {
        debugPrint('Family history stopped: $e');
        _online = false;
        _notify();
      },
    );
  }

  /// Sends everything the family history is missing. Anything that fails
  /// stays pending and is retried on the next change, or the next launch.
  Future<void> _upload() async {
    final cloud = _cloud;
    final code = _familyCode;
    if (cloud == null || code == null || !_online) return;
    final pending = await _repo.loadPending();
    await Future.wait([for (final game in pending) _uploadOne(cloud, code, game)]);
  }

  Future<void> _uploadOne(CloudHistory cloud, String code, CloudGame game) async {
    final key = '$code/${game.record.id}/${game.deleted}';
    if (!_uploading.add(key)) return;
    try {
      await cloud.save(code, game);
      if (_disposed || _familyCode != code) return;
      await _repo.markSynced(game);
      await _refresh();
    } catch (e) {
      debugPrint('Upload of ${game.record.id} failed: $e');
    } finally {
      _uploading.remove(key);
    }
  }

  Future<void> _refresh() async {
    _games = await _repo.loadAll();
    _pendingCount = (await _repo.loadPending()).length;
    _loaded = true;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _watch?.cancel();
    super.dispose();
  }
}
