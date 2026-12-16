import 'dart:async';

import 'package:dart_counter/cloud/cloud_history.dart';
import 'package:dart_counter/models/game.dart';
import 'package:dart_counter/models/game_record.dart';
import 'package:dart_counter/state/history_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// In-memory stand-in for the family database, following firestore.rules.
class FakeCloud implements CloudHistory {
  final Map<String, Map<String, CloudGame>> families = {};
  final List<StreamController<CloudSnapshot>> _watchers = [];
  bool online = true;

  @override
  Future<bool> familyExists(String code) async {
    if (!online) throw Exception('offline');
    return families.containsKey(code);
  }

  @override
  Future<void> createFamily(String code) async {
    if (!online) throw Exception('offline');
    families[code] = {};
  }

  @override
  Stream<CloudSnapshot> watch(String code) {
    late final StreamController<CloudSnapshot> controller;
    controller = StreamController(onListen: () => controller.add(_snapshot(code)));
    _watchers.add(controller);
    return controller.stream;
  }

  CloudSnapshot _snapshot(String code) => online
      ? CloudSnapshot(families[code]!.values.toList(), online: true)
      : const CloudSnapshot([], online: false);

  void broadcast() {
    for (final watcher in _watchers.where((w) => w.hasListener)) {
      watcher.add(_snapshot(families.keys.single));
    }
  }

  @override
  Future<void> save(String code, CloudGame game) async {
    if (!online) throw Exception('offline');
    final existing = families[code]![game.record.id];
    if (existing != null && existing.deleted && !game.deleted) {
      throw Exception('permission-denied');
    }
    families[code]![game.record.id] = game;
    broadcast();
  }
}

GameRecord _game(String winner, {int day = 1}) => GameRecord(
  playedAt: DateTime(2026, 1, day),
  mode: GameMode.x501,
  doubleIn: false,
  players: [
    PlayerResult(name: winner, turns: const [180], bustCount: 0, finalScore: 0, isWinner: true),
    const PlayerResult(name: 'Loser', turns: [20], bustCount: 0, finalScore: 481, isWinner: false),
  ],
);

List<String> _winners(HistoryStore store) => [for (final g in store.games) g.winner.name];

void main() {
  late FakeCloud cloud;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    cloud = FakeCloud();
  });

  Future<HistoryStore> openApp() async {
    final store = HistoryStore(connectCloud: () async => cloud);
    await store.ready;
    await pumpEventQueue();
    return store;
  }

  /// A phone with nothing saved on it, sharing the same cloud.
  Future<HistoryStore> openOnNewPhone() {
    SharedPreferences.setMockInitialValues({});
    return openApp();
  }

  test('keeps games on the phone when there is no cloud', () async {
    final store = HistoryStore();
    await store.ready;
    await store.add(_game('Alice'));

    expect(_winners(store), ['Alice']);
    expect(store.cloudAvailable, isFalse);
    await expectLater(store.createFamily(), throwsA(isA<FamilyException>()));
  });

  test('creating a family uploads games already on the phone', () async {
    final store = await openApp();
    await store.add(_game('Alice'));
    expect(cloud.families, isEmpty);

    await store.createFamily();
    await pumpEventQueue();

    expect(cloud.families[store.familyCode]!.length, 1);
    expect(store.pendingCount, 0);
    expect(store.isOnline, isTrue);
  });

  test('a lost phone is replaced by joining with the code', () async {
    final lost = await openApp();
    await lost.createFamily();
    await lost.add(_game('Bob', day: 2));
    await lost.add(_game('Alice', day: 1));
    await pumpEventQueue();
    final code = lost.familyCode!;
    lost.dispose();

    final replacement = await openOnNewPhone();
    expect(replacement.games, isEmpty);
    await replacement.joinFamily(code.toLowerCase());
    await pumpEventQueue();

    expect(_winners(replacement), ['Alice', 'Bob']);
  });

  test('joining merges both histories without duplicates', () async {
    final first = await openApp();
    await first.createFamily();
    await first.add(_game('Alice', day: 1));
    await pumpEventQueue();
    final code = first.familyCode!;
    first.dispose();

    final second = await openOnNewPhone();
    await second.add(_game('Bob', day: 2));
    await second.joinFamily(code);
    await pumpEventQueue();
    await second.leaveFamily();
    await second.joinFamily(code);
    await pumpEventQueue();

    expect(_winners(second), ['Alice', 'Bob']);
    expect(cloud.families[code]!.length, 2);
  });

  test('a game finished offline uploads after the app is reopened online', () async {
    final store = await openApp();
    await store.createFamily();
    await pumpEventQueue();
    final code = store.familyCode!;
    cloud.online = false;
    cloud.broadcast();
    await pumpEventQueue();

    await store.add(_game('Alice'));
    await pumpEventQueue();
    expect(_winners(store), ['Alice']);
    expect(store.pendingCount, 1);
    expect(cloud.families[code], isEmpty);
    store.dispose();

    cloud.online = true;
    final reopened = await openApp();
    expect(reopened.familyCode, code);
    expect(reopened.pendingCount, 0);
    expect(cloud.families[code]!.length, 1);
  });

  test('going back online uploads without reopening the app', () async {
    final store = await openApp();
    await store.createFamily();
    await pumpEventQueue();
    cloud.online = false;
    cloud.broadcast();
    await store.add(_game('Alice'));
    await pumpEventQueue();

    cloud.online = true;
    cloud.broadcast();
    await pumpEventQueue();

    expect(store.pendingCount, 0);
    expect(cloud.families.values.single.length, 1);
  });

  test('a deleted game stays deleted on a phone that still has it', () async {
    final store = await openApp();
    final game = _game('Alice');
    await store.createFamily();
    await store.add(game);
    await pumpEventQueue();

    // Another family phone deletes it.
    cloud.families.values.single[game.id] = CloudGame(game, deleted: true);
    cloud.broadcast();
    await pumpEventQueue();
    expect(store.games, isEmpty);

    // Rejoining must not bring it back.
    final code = store.familyCode!;
    await store.leaveFamily();
    await store.joinFamily(code);
    await pumpEventQueue();
    expect(store.games, isEmpty);
    expect(cloud.families[code]![game.id]!.deleted, isTrue);
    expect(store.pendingCount, 0);
  });

  test('deleting a game here marks it deleted for the family', () async {
    final store = await openApp();
    final game = _game('Alice');
    await store.createFamily();
    await store.add(game);
    await pumpEventQueue();
    await store.delete(game.id);
    await pumpEventQueue();

    expect(store.games, isEmpty);
    expect(cloud.families.values.single[game.id]!.deleted, isTrue);
  });

  test('joining explains bad codes, unknown codes and no internet', () async {
    final store = await openApp();
    Matcher says(String text) =>
        throwsA(isA<FamilyException>().having((e) => e.message, 'message', contains(text)));

    await expectLater(store.joinFamily('nope'), says('isn\'t a family code'));
    await expectLater(store.joinFamily('ABCDEFGHJKMNPQRS'), says('No family has that code'));
    cloud.online = false;
    await expectLater(store.joinFamily('ABCDEFGHJKMNPQRS'), says('internet'));
    expect(store.familyCode, isNull);
  });
}
