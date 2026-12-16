import 'dart:convert';

import 'package:dart_counter/logic/leaderboard.dart';
import 'package:dart_counter/logic/turn_stats.dart';
import 'package:dart_counter/models/game.dart';
import 'package:dart_counter/models/game_record.dart';
import 'package:flutter_test/flutter_test.dart';

GameRecord _game(String id, {required List<int> turns, TurnTotals? totals, int busts = 0}) =>
    GameRecord(
      id: id,
      playedAt: DateTime(2026, 8, 12),
      mode: GameMode.x301,
      doubleIn: false,
      players: [
        PlayerResult(
          name: 'Dad',
          turns: turns,
          bustCount: busts,
          finalScore: 0,
          isWinner: true,
          totals: totals,
        ),
      ],
    );

GameRecord _saved(GameRecord game) =>
    GameRecord.fromJson(jsonDecode(jsonEncode(game.toJson())) as Map<String, dynamic>);

void main() {
  const totals = TurnTotals(turns: 4, points: 301, best: 180, count180s: 1, countTons: 1);
  final withTurns = _game('a', turns: [180, 41, 40, 40], busts: 1);
  final withTotals = _game('b', turns: [], totals: totals, busts: 1);

  test('a game without its turns keeps its totals when saved', () {
    final stats = TurnStats.from(_saved(withTotals).players.single);
    expect(stats.average, closeTo(60.2, 0.001));
    expect(stats.highest, 180);
    expect(stats.count180s, 1);
    expect(stats.countTons, 1);
  });

  test('totals count on the win table exactly like turns do', () {
    final one = buildLeaderboard([_saved(withTurns)]).single;
    final other = buildLeaderboard([_saved(withTotals)]).single;
    expect((other.wins, other.games, other.average, other.bestTurn), (
      one.wins,
      one.games,
      one.average,
      one.bestTurn,
    ));
    expect(buildLeaderboard([withTurns, withTotals]).single.average, closeTo(60.2, 0.001));
  });

  test('a normal game is saved without totals', () {
    expect((withTurns.toJson()['players'] as List).single, isNot(contains('totals')));
  });
}
