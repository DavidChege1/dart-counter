import 'package:dart_counter/logic/checkout_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

const knownImpossible = {169, 168, 166, 165, 163, 162, 159};

int _dartValue(String label) {
  if (label == 'BULL') return 50;
  if (label.startsWith('T')) return int.parse(label.substring(1)) * 3;
  if (label.startsWith('D')) return int.parse(label.substring(1)) * 2;
  return int.parse(label);
}

void main() {
  test('no suggestion below 2 or above 170', () {
    expect(CheckoutCalculator.suggest(1).isPossible, isFalse);
    expect(CheckoutCalculator.suggest(0).isPossible, isFalse);
    expect(CheckoutCalculator.suggest(-5).isPossible, isFalse);
    expect(CheckoutCalculator.suggest(171).isPossible, isFalse);
  });

  test('known impossible checkouts have no suggestion', () {
    for (final value in knownImpossible) {
      expect(
        CheckoutCalculator.suggest(value).isPossible,
        isFalse,
        reason: '$value should have no valid 3-dart double-out finish',
      );
    }
  });

  test('every other value from 2 to 170 has a valid suggestion', () {
    for (var remaining = 2; remaining <= 170; remaining++) {
      if (knownImpossible.contains(remaining)) continue;
      final suggestion = CheckoutCalculator.suggest(remaining);
      expect(
        suggestion.isPossible,
        isTrue,
        reason: '$remaining should have a valid finish',
      );

      final total = suggestion.darts.fold<int>(0, (sum, d) => sum + _dartValue(d));
      expect(total, remaining, reason: 'darts for $remaining must sum exactly');

      final lastDart = suggestion.darts.last;
      final isDouble = lastDart == 'BULL' || lastDart.startsWith('D');
      expect(isDouble, isTrue, reason: 'finish for $remaining must end on a double');
    }
  });

  test('170 finishes with T20, T20, BULL', () {
    expect(CheckoutCalculator.suggest(170).darts, ['T20', 'T20', 'BULL']);
  });

  test('40 finishes with a single D20', () {
    expect(CheckoutCalculator.suggest(40).darts, ['D20']);
  });

  test('32 finishes with a single D16', () {
    expect(CheckoutCalculator.suggest(32).darts, ['D16']);
  });

  test('respects dartsLeftInTurn limit', () {
    // 170 needs 3 darts; with only 2 left it must be impossible.
    final suggestion = CheckoutCalculator.suggest(170, dartsLeftInTurn: 2);
    expect(suggestion.isPossible, isFalse);
  });
}
