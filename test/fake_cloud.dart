import 'dart:async';

import 'package:dart_counter/cloud/cloud_history.dart';
import 'package:dart_counter/models/dart_group.dart';

/// In-memory stand-in for the groups' database, following firestore.rules.
class FakeServer {
  final Map<String, DartGroup> groups = {};
  final Map<String, Map<String, CloudGame>> games = {};
  final List<(String, StreamController<CloudSnapshot>)> _watchers = [];
  bool online = true;

  CloudSnapshot _snapshot(String code) => online
      ? CloudSnapshot(games[code]!.values.toList(), online: true)
      : const CloudSnapshot([], online: false);

  void broadcast() {
    for (final (code, watcher) in _watchers) {
      if (watcher.hasListener) watcher.add(_snapshot(code));
    }
  }
}

/// One phone's connection to the [FakeServer].
class FakeCloud implements CloudHistory {
  final FakeServer server;
  @override
  final String userId;

  FakeCloud(this.server, this.userId);

  void _needInternet() {
    if (!server.online) throw Exception('offline');
  }

  @override
  Future<DartGroup?> findGroup(String code) async {
    _needInternet();
    return server.groups[code];
  }

  @override
  Future<DartGroup> createGroup(String code, String name) async {
    _needInternet();
    server.games[code] = {};
    return server.groups[code] = DartGroup(code: code, name: name, owner: userId);
  }

  @override
  Stream<CloudSnapshot> watch(String code) {
    late final StreamController<CloudSnapshot> controller;
    controller = StreamController(onListen: () => controller.add(server._snapshot(code)));
    server._watchers.add((code, controller));
    return controller.stream;
  }

  @override
  Future<void> save(String code, CloudGame game) async {
    _needInternet();
    final existing = server.games[code]![game.record.id];
    final savedBy = game.savedBy ?? userId;
    final allowed = existing == null
        ? savedBy == userId
        : savedBy == existing.savedBy &&
              (game.deleted || !existing.deleted) &&
              (savedBy == userId || server.groups[code]!.owner == userId);
    if (!allowed) throw Exception('permission-denied');
    server.games[code]![game.record.id] = CloudGame(
      game.record,
      deleted: game.deleted,
      savedBy: savedBy,
    );
    server.broadcast();
  }
}
