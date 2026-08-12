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
      expect(loaded.first.players.first.name, 'Alice');
    });

    test('multiple adds accumulate in order', () async {
      final repo = HistoryRepository();
      await repo.add(_record('Alice'));
      await repo.add(_record('Bob'));

      final loaded = await repo.loadAll();
      expect(loaded.length, 2);
      expect(loaded[0].players.first.name, 'Alice');
      expect(loaded[1].players.first.name, 'Bob');
    });

    test('clear empties the stored history', () async {
      final repo = HistoryRepository();
      await repo.add(_record('Alice'));
      await repo.clear();

      expect(await repo.loadAll(), isEmpty);
    });
  });
}
