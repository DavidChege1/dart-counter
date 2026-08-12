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
    final totalTurns = result.turns.length + result.bustCount;
    final sum = result.turns.fold(0, (a, b) => a + b);
    return TurnStats(
      average: totalTurns == 0 ? 0 : sum / totalTurns,
      highest: result.turns.isEmpty ? 0 : result.turns.reduce((a, b) => a > b ? a : b),
      count180s: result.turns.where((t) => t == 180).length,
      countTons: result.turns.where((t) => t >= 100).length,
    );
  }
}
