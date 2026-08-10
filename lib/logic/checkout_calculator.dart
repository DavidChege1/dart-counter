import 'dart_values.dart';

/// A suggested sequence of darts (e.g. ["T20", "T20", "BULL"]) that finishes
/// a leg from the given remaining score, always ending on a double.
class CheckoutSuggestion {
  final List<String> darts;

  const CheckoutSuggestion(this.darts);

  bool get isPossible => darts.isNotEmpty;
}

/// Finds a valid double-out finish for a given remaining score using a
/// bounded search over real dart values, rather than a hand-copied table.
class CheckoutCalculator {
  static final Map<int, String> _anyDartLabel = _buildAnyDartLabels();
  static final Map<int, String> _doubleLabel = _buildDoubleLabels();
  static final List<int> _anyValuesDescending = _anyDartLabel.keys.toList()
    ..sort((a, b) => b.compareTo(a));

  /// Suggests the fewest-dart finish for [remaining], searching only within
  /// [dartsLeftInTurn] darts (defaults to a fresh 3-dart turn).
  static CheckoutSuggestion suggest(int remaining, {int dartsLeftInTurn = 3}) {
    if (remaining <= 1 || remaining > 170) {
      return const CheckoutSuggestion([]);
    }
    for (var dartCount = 1; dartCount <= dartsLeftInTurn; dartCount++) {
      final result = _search(remaining, dartCount);
      if (result != null) return CheckoutSuggestion(result);
    }
    return const CheckoutSuggestion([]);
  }

  /// Depth-first search for a combination of [dartsLeft] darts summing
  /// exactly to [remaining], with the final dart always a double.
  static List<String>? _search(int remaining, int dartsLeft) {
    if (dartsLeft == 1) {
      final label = _doubleLabel[remaining];
      return label == null ? null : [label];
    }
    for (final value in _anyValuesDescending) {
      // The remaining darts after this one still need to land a double
      // worth at least 2, so this dart can't take more than remaining - 2.
      if (value > remaining - 2) continue;
      final rest = _search(remaining - value, dartsLeft - 1);
      if (rest != null) return [_anyDartLabel[value]!, ...rest];
    }
    return null;
  }

  static Map<int, String> _buildAnyDartLabels() {
    final map = <int, String>{};
    for (final v in singleValues) {
      map[v] = v == 25 ? '25' : '$v';
    }
    for (final v in doubleValues) {
      map[v] = v == 50 ? 'BULL' : 'D${v ~/ 2}';
    }
    for (final v in tripleValues) {
      map[v] = 'T${v ~/ 3}';
    }
    return map;
  }

  static Map<int, String> _buildDoubleLabels() {
    final map = <int, String>{};
    for (final v in doubleValues) {
      map[v] = v == 50 ? 'BULL' : 'D${v ~/ 2}';
    }
    return map;
  }
}
