import 'dart:math';

import '../models/game_record.dart';
import 'player_names.dart';

/// One person's record across every saved game.
class LeaderboardEntry {
  final String name;

  /// 1 for the most wins. People with the same number of wins share a rank.
  final int rank;
  final int wins;
  final int games;

  /// Points per turn over all games, counting busts as turns.
  final double average;
  final int bestTurn;

  const LeaderboardEntry({
    required this.name,
    required this.rank,
    required this.wins,
    required this.games,
    required this.average,
    required this.bestTurn,
  });
}

class _Totals {
  String name = '';
  int wins = 0, games = 0, points = 0, turns = 0, bestTurn = 0;

  double get average => turns == 0 ? 0 : points / turns;
}

/// Most wins first; equal wins are ordered by who needed fewer games, then by
/// average. Expects [games] oldest first.
List<LeaderboardEntry> buildLeaderboard(List<GameRecord> games) {
  final totals = <String, _Totals>{};
  for (final game in games) {
    for (final player in game.players) {
      final t = totals.putIfAbsent(playerKey(player.name), _Totals.new);
      t.name = tidyName(player.name);
      t.games++;
      if (player.isWinner) t.wins++;
      t.points += player.turns.fold(0, (a, b) => a + b);
      t.turns += player.turns.length + player.bustCount;
      t.bestTurn = player.turns.fold(t.bestTurn, max);
    }
  }
  final sorted = totals.values.toList()
    ..sort((a, b) {
      if (a.wins != b.wins) return b.wins.compareTo(a.wins);
      if (a.games != b.games) return a.games.compareTo(b.games);
      return b.average.compareTo(a.average);
    });
  return [
    for (final t in sorted)
      LeaderboardEntry(
        name: t.name,
        rank: 1 + sorted.where((other) => other.wins > t.wins).length,
        wins: t.wins,
        games: t.games,
        average: t.average,
        bestTurn: t.bestTurn,
      ),
  ];
}
