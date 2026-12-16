import 'dart:async';

import 'package:flutter/foundation.dart';

import '../cloud/cloud_history.dart';
import '../cloud/group_code.dart';
import '../logic/player_names.dart';
import '../models/dart_group.dart';
import '../models/game_record.dart';
import 'history_repository.dart';

/// A problem joining or creating a group, worded for the user.
class GroupException implements Exception {
  final String message;
  const GroupException(this.message);
}

/// The game histories as the app sees them: one per group this phone is in,
/// each kept in step with the cloud, plus the games that are only on this
/// phone. Methods take a group's code, or null for this phone only.
class HistoryStore extends ChangeNotifier {
  static const maxNameLength = 40;

  final HistoryRepository _repo;
  final Future<CloudHistory?> Function() _connectCloud;
  final Duration _timeout;

  CloudHistory? _cloud;
  final Map<String, StreamSubscription<CloudSnapshot>> _watches = {};
  final Set<String> _online = {};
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
  List<StoredGame> _games = const [];
  List<DartGroup> _groups = const [];
  String? _selected;

  bool get isLoaded => _loaded;

  /// False when this build has no cloud, so there are no groups to join.
  bool get cloudAvailable => _cloud != null;

  /// The groups this phone is in, in the order they were joined.
  List<DartGroup> get groups => _groups;

  DartGroup? group(String? code) {
    for (final group in _groups) {
      if (group.code == code) return group;
    }
    return null;
  }

  /// The group new games go to, or null for this phone only.
  String? get selected => _selected;

  /// Oldest first.
  List<GameRecord> gamesIn(String? group) => [
    for (final game in _games)
      if (game.group == group && !game.deleted) game.record,
  ];

  /// Games not yet confirmed as saved in the group's history.
  int pendingIn(String group) => _pending(group).length;
  bool isOnline(String group) => _online.contains(group);

  bool isOwner(DartGroup group) => group.owner == _cloud?.userId;

  /// A group's game can only be deleted by the phone that saved it, or the
  /// one that created the group. The database enforces this too.
  bool canDelete(String id, String? group) {
    if (group == null) return true;
    final inGroup = this.group(group);
    if (inGroup != null && isOwner(inGroup)) return true;
    return _games.any(
      (g) =>
          g.group == group &&
          g.record.id == id &&
          (g.savedBy == null || g.savedBy == _cloud?.userId),
    );
  }

  Future<void> _start() async {
    _groups = await _repo.loadGroups();
    _selected = group(await _repo.loadSelected())?.code;
    await _refresh();
    _cloud = await _connectCloud();
    if (_disposed) return;
    for (final group in _groups) {
      _watch(group.code);
    }
    _notify();
  }

  Future<void> select(String? group) async {
    _selected = this.group(group)?.code;
    _notify();
    await _repo.saveSelected(_selected);
  }

  /// Kept on this phone only if it has left [group] in the meantime.
  Future<void> add(GameRecord game, {String? group}) async {
    final code = this.group(group)?.code;
    await _repo.add(game, group: code);
    await _refresh();
    if (code != null) unawaited(_upload(code));
  }

  Future<void> delete(String id, {String? group}) async {
    await _repo.delete(id, group: group);
    await _refresh();
    if (group != null) unawaited(_upload(group));
  }

  Future<void> move(Iterable<String> ids, {String? from, String? to}) async {
    await _repo.move(ids, from: from, to: to);
    await _refresh();
    for (final code in [from, to].nonNulls) {
      unawaited(_upload(code));
    }
  }

  Future<DartGroup> createGroup(String input) async {
    final name = tidyName(input);
    if (name.isEmpty) throw const GroupException('Give the group a name.');
    if (name.length > maxNameLength) {
      throw const GroupException('That name is too long. Use up to $maxNameLength letters.');
    }
    final group = await _reach((cloud) => cloud.createGroup(GroupCode.generate(), name));
    await _enter(group);
    return group;
  }

  Future<DartGroup> joinGroup(String input) async {
    final code = GroupCode.parse(input);
    if (code == null) {
      throw const GroupException('That isn\'t a group code. It has 16 letters and numbers.');
    }
    if (group(code) case final joined?) {
      throw GroupException('This phone is already in ${joined.name}.');
    }
    final found = await _reach((cloud) => cloud.findGroup(code));
    if (found == null) {
      throw const GroupException('No group has that code. Check it and try again.');
    }
    await _enter(found);
    return found;
  }

  /// Stops syncing. The group keeps its history, and the games this phone
  /// saved stay here too.
  Future<void> leaveGroup(String code) async {
    // Not awaited: it can wait on the network, and no more arrives anyway.
    unawaited(_watches.remove(code)?.cancel());
    _online.remove(code);
    _groups = [
      for (final group in _groups)
        if (group.code != code) group,
    ];
    await _repo.saveGroups(_groups);
    if (_selected == code) await select(null);
    await _repo.detachGroup(code, _cloud?.userId);
    await _refresh();
  }

  Future<T> _reach<T>(Future<T> Function(CloudHistory cloud) request) async {
    final cloud = _cloud;
    if (cloud == null) throw const GroupException('Groups aren\'t set up in this app.');
    try {
      return await request(cloud).timeout(_timeout);
    } catch (e) {
      debugPrint('Group request failed: $e');
      throw const GroupException('Couldn\'t reach the group. Check your internet and try again.');
    }
  }

  Future<void> _enter(DartGroup group) async {
    _groups = [..._groups, group];
    await _repo.saveGroups(_groups);
    await select(group.code);
    _watch(group.code);
  }

  void _watch(String code) {
    final cloud = _cloud;
    if (cloud == null) return;
    _watches[code]?.cancel();
    _watches[code] = cloud.watch(code).listen(
      (snapshot) async {
        if (_disposed || group(code) == null) return;
        await _repo.mergeCloud(code, snapshot.games);
        if (_disposed || group(code) == null) return;
        snapshot.online ? _online.add(code) : _online.remove(code);
        await _refresh();
        unawaited(_upload(code));
      },
      onError: (Object e) {
        debugPrint('Group history stopped: $e');
        _online.remove(code);
        _notify();
      },
    );
  }

  Iterable<StoredGame> _pending(String group) =>
      _games.where((game) => game.group == group && !game.synced);

  /// Sends everything the group's history is missing. Anything that fails
  /// stays pending and is retried on the next change, or the next launch.
  Future<void> _upload(String code) async {
    final cloud = _cloud;
    if (cloud == null || group(code) == null || !isOnline(code)) return;
    await Future.wait([for (final game in _pending(code).toList()) _uploadOne(cloud, code, game)]);
  }

  Future<void> _uploadOne(CloudHistory cloud, String code, StoredGame stored) async {
    final key = '$code/${stored.record.id}/${stored.deleted}';
    if (!_uploading.add(key)) return;
    final game = CloudGame(stored.record, deleted: stored.deleted, savedBy: stored.savedBy);
    try {
      await cloud.save(code, game);
      if (_disposed || group(code) == null) return;
      await _repo.markSynced(game, code, cloud.userId);
      await _refresh();
    } catch (e) {
      debugPrint('Upload of ${stored.record.id} failed: $e');
    } finally {
      _uploading.remove(key);
    }
  }

  Future<void> _refresh() async {
    _games = await _repo.loadAll();
    _loaded = true;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final watch in _watches.values) {
      watch.cancel();
    }
    super.dispose();
  }
}
