import 'package:dart_counter/logic/expression_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('evaluateExpression', () {
    test('adds a simple sum', () {
      expect(evaluateExpression('20+20+5'), 45);
    });

    test('respects multiplication precedence over addition', () {
      expect(evaluateExpression('2+3*4'), 14);
    });

    test('handles a triple-value style multiplication', () {
      expect(evaluateExpression('20*3'), 60);
    });

    test('subtracts and divides', () {
      expect(evaluateExpression('100-40'), 60);
      expect(evaluateExpression('100/4'), 25);
    });

    test('handles decimals', () {
      expect(evaluateExpression('1.5*2'), 3);
    });

    test('accepts the display multiplication/division symbols', () {
      expect(evaluateExpression('20×3'), 60);
      expect(evaluateExpression('100÷4'), 25);
    });

    test('returns null for an empty expression', () {
      expect(evaluateExpression(''), isNull);
    });

    test('returns null for a trailing operator', () {
      expect(evaluateExpression('20+'), isNull);
    });

    test('returns null for a leading operator', () {
      expect(evaluateExpression('+20'), isNull);
    });

    test('returns null for division by zero', () {
      expect(evaluateExpression('20/0'), isNull);
    });

    test('returns null for garbage input', () {
      expect(evaluateExpression('twenty'), isNull);
    });
  });
}
