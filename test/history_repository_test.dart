import 'package:dart_counter/models/game.dart';
import 'package:dart_counter/models/game_record.dart';
import 'package:dart_counter/state/history_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameRecord _record(String winnerName) {
  return GameRecord(
    playedAt: DateTime(2026, 1, 1),
    mode: GameMode.x501,
    doubleIn: false,
    players: [
      PlayerResult(name: winnerName, turns: const [180], bustCount: 0, finalScore: 0, isWinner: true),
      const PlayerResult(name: 'Loser', turns: [20], bustCount: 0, finalScore: 300, isWinner: false),
    ],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('HistoryRepository', () {
    test('loadAll returns an empty list when nothing has been saved', () async {
      final repo = HistoryRepository();
      expect(await repo.loadAll(), isEmpty);
    });

    test('add persists a record retrievable by loadAll', () async {
      final repo = HistoryRepository();
      await repo.add(_record('Alice'));

      final loaded = await repo.loadAll();
      expect(loaded.length, 1);
      expect(loaded.first.record.players.first.name, 'Alice');
    });

    test('multiple adds accumulate in order', () async {
      final repo = HistoryRepository();
      await repo.add(_record('Alice'));
      await repo.add(_record('Bob'));

      final loaded = await repo.loadAll();
      expect(loaded.length, 2);
      expect(loaded[0].record.players.first.name, 'Alice');
      expect(loaded[1].record.players.first.name, 'Bob');
    });

    test('loads games saved by v1.1.0, with an id that stays the same', () async {
      SharedPreferences.setMockInitialValues({
        'game_history': [
          '{"playedAt":"2026-08-12T10:30:00.123456","mode":"x501","doubleIn":false,"players":'
              '[{"name":"Alice","turns":[180],"bustCount":0,"finalScore":0,"isWinner":true}]}',
        ],
      });
      final first = (await HistoryRepository().loadAll()).single.record;
      final second = (await HistoryRepository().loadAll()).single.record;

      expect(first.playedAt, DateTime(2026, 8, 12, 10, 30, 0, 123, 456));
      expect(first.winner.name, 'Alice');
      expect(second.id, first.id);
    });

    test('keeps games it cannot read when saving others', () async {
      SharedPreferences.setMockInitialValues({
        'game_history': ['{"mode":"from-the-future"}'],
      });
      final repo = HistoryRepository();
      await repo.add(_record('Alice'));

      expect((await repo.loadAll()).length, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('game_history')!.first, contains('from-the-future'));
    });

    test('saving several games at once loses none', () async {
      final repo = HistoryRepository();
      await Future.wait([for (var i = 0; i < 10; i++) repo.add(_record('P$i'))]);
      expect((await repo.loadAll()).length, 10);
    });
  });
}
