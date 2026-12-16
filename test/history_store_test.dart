import 'package:dart_counter/cloud/cloud_history.dart';
import 'package:dart_counter/models/dart_group.dart';
import 'package:dart_counter/models/game.dart';
import 'package:dart_counter/models/game_record.dart';
import 'package:dart_counter/state/history_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_cloud.dart';

GameRecord _game(String winner, {int day = 1}) => GameRecord(
  playedAt: DateTime(2026, 1, day),
  mode: GameMode.x501,
  doubleIn: false,
  players: [
    PlayerResult(name: winner, turns: const [180], bustCount: 0, finalScore: 0, isWinner: true),
    const PlayerResult(name: 'Loser', turns: [20], bustCount: 0, finalScore: 481, isWinner: false),
  ],
);

List<String> _winners(HistoryStore store, String? group) => [
  for (final g in store.gamesIn(group)) g.winner.name,
];

void main() {
  late FakeServer server;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = FakeServer();
  });

  Future<HistoryStore> openApp([String phone = 'phone1']) async {
    final store = HistoryStore(connectCloud: () async => FakeCloud(server, phone));
    await store.ready;
    await pumpEventQueue();
    return store;
  }

  /// A phone with nothing saved on it, sharing the same server.
  Future<HistoryStore> openOnNewPhone([String phone = 'phone2']) {
    SharedPreferences.setMockInitialValues({});
    return openApp(phone);
  }

  /// A group made by another phone, holding one game that phone saved.
  DartGroup othersGroup(String code, String winner) {
    final game = _game(winner);
    server.games[code] = {game.id: CloudGame(game, savedBy: 'other')};
    return server.groups[code] = DartGroup(code: code, name: 'Group $winner', owner: 'other');
  }

  const codeA = 'AAAABBBBCCCCDDDD';
  const codeB = 'EEEEFFFFGGGGHHHH';

  test('keeps games on the phone when there is no cloud', () async {
    final store = HistoryStore();
    await store.ready;
    await store.add(_game('Alice'));

    expect(_winners(store, null), ['Alice']);
    expect(store.cloudAvailable, isFalse);
    await expectLater(store.createGroup('Family'), throwsA(isA<GroupException>()));
  });

  test('creating or joining a group never uploads games already on the phone', () async {
    othersGroup(codeA, 'Zoe');
    final store = await openApp();
    await store.add(_game('Alice'));
    final family = await store.createGroup('  Our   family ');
    await store.joinGroup(codeA);
    await pumpEventQueue();

    expect(family.name, 'Our family');
    expect(server.games[family.code], isEmpty);
    expect(server.games[codeA]!.length, 1);
    expect(_winners(store, null), ['Alice']);
    expect(_winners(store, codeA), ['Zoe']);
  });

  test('games stay in the group they were played in', () async {
    othersGroup(codeA, 'Zoe');
    othersGroup(codeB, 'Yan');
    final store = await openApp();
    await store.joinGroup(codeA);
    await store.joinGroup(codeB);
    await store.add(_game('Alice', day: 2), group: codeA);
    await store.add(_game('Bob', day: 2), group: codeB);
    await store.add(_game('Guest', day: 2));
    await pumpEventQueue();

    expect(_winners(store, codeA), ['Zoe', 'Alice']);
    expect(_winners(store, codeB), ['Yan', 'Bob']);
    expect(_winners(store, null), ['Guest']);
    expect(server.games[codeA]!.length, 2);
    expect(server.games[codeB]!.length, 2);
    expect(store.pendingIn(codeA) + store.pendingIn(codeB), 0);
  });

  test('chosen games can be added to a group', () async {
    final store = await openApp();
    final alice = _game('Alice', day: 1);
    await store.add(alice);
    await store.add(_game('Bob', day: 2));
    final group = await store.createGroup('Family');
    await store.move([alice.id], to: group.code);
    await pumpEventQueue();

    expect(_winners(store, group.code), ['Alice']);
    expect(_winners(store, null), ['Bob']);
    expect(server.games[group.code]!.keys, [alice.id]);
  });

  test('a game saved to the wrong group can be moved, even back again', () async {
    final store = await openApp();
    final family = await store.createGroup('Family');
    final friends = await store.createGroup('Friends');
    await store.add(_game('Alice'), group: family.code);
    await pumpEventQueue();

    await store.move([store.gamesIn(family.code).single.id], from: family.code, to: friends.code);
    await pumpEventQueue();
    expect(_winners(store, family.code), isEmpty);
    expect(_winners(store, friends.code), ['Alice']);
    expect(server.games[family.code]!.values.single.deleted, isTrue);

    await store.move([store.gamesIn(friends.code).single.id], from: friends.code, to: family.code);
    await pumpEventQueue();
    expect(_winners(store, family.code), ['Alice']);
    expect(_winners(store, friends.code), isEmpty);
    expect(server.games[family.code]!.values.where((g) => !g.deleted).length, 1);
    expect(store.pendingIn(family.code) + store.pendingIn(friends.code), 0);
  });

  test('a lost phone is replaced by joining with the code', () async {
    final lost = await openApp();
    final group = await lost.createGroup('Family');
    await lost.add(_game('Bob', day: 2), group: group.code);
    await lost.add(_game('Alice', day: 1), group: group.code);
    await pumpEventQueue();
    lost.dispose();

    final replacement = await openOnNewPhone();
    expect(replacement.groups, isEmpty);
    final joined = await replacement.joinGroup(group.code.toLowerCase());
    await pumpEventQueue();

    expect(joined.name, 'Family');
    expect(_winners(replacement, group.code), ['Alice', 'Bob']);
  });

  test('leaving keeps the games this phone saved, and only those', () async {
    othersGroup(codeA, 'Zoe');
    final store = await openApp();
    await store.joinGroup(codeA);
    await store.add(_game('Alice', day: 2), group: codeA);
    await pumpEventQueue();
    await store.leaveGroup(codeA);
    expect(store.groups, isEmpty);
    expect(store.selected, isNull);
    expect(_winners(store, null), ['Alice']);

    // Rejoining puts it back instead of making a second copy.
    await store.joinGroup(codeA);
    await pumpEventQueue();
    expect(_winners(store, codeA), ['Zoe', 'Alice']);
    expect(_winners(store, null), isEmpty);
    expect(server.games[codeA]!.length, 2);
  });

  test('leaving never takes one group\'s games into another', () async {
    othersGroup(codeA, 'Zoe');
    othersGroup(codeB, 'Yan');
    final store = await openApp();
    await store.joinGroup(codeA);
    await pumpEventQueue();
    await store.leaveGroup(codeA);
    await store.joinGroup(codeB);
    await pumpEventQueue();
    expect(server.games[codeB]!.length, 1);
    expect(_winners(store, codeB), ['Yan']);
  });

  test('leaving without internet keeps a game that was never uploaded', () async {
    final store = await openApp();
    final group = await store.createGroup('Family');
    await pumpEventQueue();
    server.online = false;
    server.broadcast();
    await pumpEventQueue();
    await store.add(_game('Alice'), group: group.code);
    await store.leaveGroup(group.code);
    expect(_winners(store, null), ['Alice']);
  });

  test('a game finished after leaving its group is kept on the phone', () async {
    final store = await openApp();
    final group = await store.createGroup('Family');
    await store.leaveGroup(group.code);
    await store.add(_game('Alice'), group: group.code);
    expect(_winners(store, null), ['Alice']);
  });

  test('a game finished offline uploads after the app is reopened online', () async {
    final store = await openApp();
    final code = (await store.createGroup('Family')).code;
    await pumpEventQueue();
    server.online = false;
    server.broadcast();
    await pumpEventQueue();

    await store.add(_game('Alice'), group: code);
    await pumpEventQueue();
    expect(_winners(store, code), ['Alice']);
    expect(store.pendingIn(code), 1);
    expect(server.games[code], isEmpty);
    store.dispose();

    server.online = true;
    final reopened = await openApp();
    expect(reopened.groups.single.name, 'Family');
    expect(reopened.selected, code);
    expect(reopened.pendingIn(code), 0);
    expect(server.games[code]!.length, 1);
  });

  test('going back online uploads without reopening the app', () async {
    final store = await openApp();
    final code = (await store.createGroup('Family')).code;
    await pumpEventQueue();
    server.online = false;
    server.broadcast();
    await pumpEventQueue();
    expect(store.isOnline(code), isFalse);
    await store.add(_game('Alice'), group: code);
    await pumpEventQueue();

    server.online = true;
    server.broadcast();
    await pumpEventQueue();
    expect(store.isOnline(code), isTrue);
    expect(store.pendingIn(code), 0);
    expect(server.games[code]!.length, 1);
  });

  test('a game deleted by the group stays deleted here', () async {
    othersGroup(codeA, 'Zoe');
    final store = await openApp();
    await store.joinGroup(codeA);
    await pumpEventQueue();
    final game = store.gamesIn(codeA).single;
    server.games[codeA]![game.id] = CloudGame(game, deleted: true, savedBy: 'other');
    server.broadcast();
    await pumpEventQueue();
    expect(store.gamesIn(codeA), isEmpty);

    await store.leaveGroup(codeA);
    await store.joinGroup(codeA);
    await pumpEventQueue();
    expect(store.gamesIn(codeA), isEmpty);
    expect(store.pendingIn(codeA), 0);
  });

  test('only the saver or the group\'s creator can delete a game', () async {
    final owner = await openApp('owner');
    final code = (await owner.createGroup('Friends')).code;
    final ownersGame = _game('Owner', day: 1);
    await owner.add(ownersGame, group: code);
    await pumpEventQueue();
    owner.dispose();

    final member = await openOnNewPhone('member');
    await member.joinGroup(code);
    final membersGame = _game('Member', day: 2);
    final membersOther = _game('Member', day: 3);
    await member.add(membersGame, group: code);
    await member.add(membersOther, group: code);
    await pumpEventQueue();
    expect(member.canDelete(ownersGame.id, code), isFalse);
    expect(member.canDelete(membersGame.id, code), isTrue);
    await member.delete(membersGame.id, group: code);
    await pumpEventQueue();
    expect(server.games[code]![membersGame.id]!.deleted, isTrue);
    member.dispose();

    final ownerAgain = await openOnNewPhone('owner');
    await ownerAgain.joinGroup(code);
    await pumpEventQueue();
    expect(ownerAgain.canDelete(membersOther.id, code), isTrue);
    await ownerAgain.delete(membersOther.id, group: code);
    await pumpEventQueue();
    expect(server.games[code]![membersOther.id]!.deleted, isTrue);
    expect(server.games[code]![membersOther.id]!.savedBy, 'member');
    expect(ownerAgain.pendingIn(code), 0);
  });

  test('joining explains bad codes, unknown codes, repeats and no internet', () async {
    final store = await openApp();
    Matcher says(String text) =>
        throwsA(isA<GroupException>().having((e) => e.message, 'message', contains(text)));

    await expectLater(store.joinGroup('nope'), says('isn\'t a group code'));
    await expectLater(store.joinGroup(codeA), says('No group has that code'));
    await expectLater(store.createGroup('  '), says('name'));
    await expectLater(store.createGroup('x' * 41), says('too long'));
    final group = await store.createGroup('Family');
    await expectLater(store.joinGroup(group.code), says('already in Family'));
    server.online = false;
    await expectLater(store.joinGroup(codeA), says('internet'));
    expect(store.groups.length, 1);
  });
}
