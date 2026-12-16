import '../models/game_record.dart';

/// Per-player stats derived from a finished game's [PlayerResult], for
/// display on the history detail view.
class TurnStats {
  final double average;
  final int highest;
  final int count180s;
  final int countTons;

  const TurnStats({
    required this.average,
    required this.highest,
    required this.count180s,
    required this.countTons,
  });

  factory TurnStats.from(PlayerResult result) {
    final totals = result.totals;
    final totalTurns = totals.turns + result.bustCount;
    return TurnStats(
      average: totalTurns == 0 ? 0 : totals.points / totalTurns,
      highest: totals.best,
      count180s: totals.count180s,
      countTons: totals.countTons,
    );
  }
}
