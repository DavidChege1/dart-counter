import 'package:dart_counter/logic/turn_stats.dart';
import 'package:dart_counter/models/game_record.dart';
import 'package:flutter_test/flutter_test.dart';

PlayerResult _result({required List<int> turns, int bustCount = 0}) {
  return PlayerResult(
    name: 'Test',
    turns: turns,
    bustCount: bustCount,
    finalScore: 0,
    isWinner: true,
  );
}

void main() {
  group('TurnStats.from', () {
    test('averages turns over turns thrown, including busts', () {
      final stats = TurnStats.from(_result(turns: [60, 40], bustCount: 1));
      // (60 + 40) / (2 turns + 1 bust) = 33.33...
      expect(stats.average, closeTo(33.33, 0.01));
    });

    test('finds the highest turn', () {
      final stats = TurnStats.from(_result(turns: [60, 180, 41]));
      expect(stats.highest, 180);
    });

    test('counts 180s and tons separately', () {
      final stats = TurnStats.from(_result(turns: [180, 180, 100, 99, 45]));
      expect(stats.count180s, 2);
      expect(stats.countTons, 3, reason: '180, 180, and 100 are all >= 100');
    });

    test('handles no turns at all without dividing by zero', () {
      final stats = TurnStats.from(_result(turns: []));
      expect(stats.average, 0);
      expect(stats.highest, 0);
      expect(stats.count180s, 0);
      expect(stats.countTons, 0);
    });

    test('handles all-bust turns without dividing by zero', () {
      final stats = TurnStats.from(_result(turns: [], bustCount: 3));
      expect(stats.average, 0);
    });
  });
}
