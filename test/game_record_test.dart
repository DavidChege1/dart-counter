import 'package:dart_counter/models/game.dart';
import 'package:dart_counter/models/game_record.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GameRecord JSON round-trip', () {
    test('preserves all fields through toJson/fromJson', () {
      final record = GameRecord(
        playedAt: DateTime(2026, 8, 12, 10, 30),
        mode: GameMode.x501,
        doubleIn: true,
        players: const [
          PlayerResult(
            name: 'Alice',
            turns: [60, 100, 41],
            bustCount: 1,
            finalScore: 0,
            isWinner: true,
          ),
          PlayerResult(
            name: 'Bob',
            turns: [26, 45],
            bustCount: 0,
            finalScore: 210,
            isWinner: false,
          ),
        ],
      );

      final restored = GameRecord.fromJson(record.toJson());

      expect(restored.playedAt, record.playedAt);
      expect(restored.mode, GameMode.x501);
      expect(restored.doubleIn, isTrue);
      expect(restored.players.length, 2);
      expect(restored.players[0].name, 'Alice');
      expect(restored.players[0].turns, [60, 100, 41]);
      expect(restored.players[0].bustCount, 1);
      expect(restored.players[0].finalScore, 0);
      expect(restored.players[0].isWinner, isTrue);
      expect(restored.players[1].isWinner, isFalse);
    });

    test('builds a record from an in-progress DartGame', () {
      final game = DartGame(mode: GameMode.x301, playerNames: ['Alice', 'Bob']);
      game.applyTurnScore(60); // Alice: 241
      game.applyTurnScore(0); // Bob misses
      game.applyTurnScore(180); // Alice: 61, bust attempt below
      game.applyTurnScore(0); // Bob misses
      game.applyTurnScore(65); // Alice busts (61 - 65 < 0)

      final record = GameRecord.fromGame(game);

      expect(record.mode, GameMode.x301);
      expect(record.doubleIn, isFalse);
      expect(record.players[0].name, 'Alice');
      expect(record.players[0].turns, [60, 180]);
      expect(record.players[0].bustCount, 1);
      expect(record.players[1].name, 'Bob');
    });
  });
}
