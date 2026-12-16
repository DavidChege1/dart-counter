import 'package:dart_counter/logic/voice_command.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int? score(String heard) => switch (parseVoiceCommand([heard])) {
    ScoreCommand(:final total) => total,
    _ => null,
  };

  void understands(Map<String, int?> phrases) {
    phrases.forEach((heard, total) {
      test('"$heard" is ${total ?? 'not a score'}', () => expect(score(heard), total));
    });
  }

  group('single scores', () {
    understands({
      '26': 26,
      'forty one': 41,
      'sixty': 60,
      'sixteen': 16,
      'one forty': 140,
      'one eighty': 180,
      '1 40': 140,
      '1:40': 140,
      'one twenty five': 125,
      'one hundred': 100,
      'a hundred and forty': 140,
      'One hundred and eighty!': 180,
      '100 and 40': 140,
      'ton': 100,
      'ton eighty': 180,
      'I scored 85 points': 85,
      'miss': 0,
      'missed': 0,
      'no score': 0,
      'bull': 50,
      "bull's eye": 50,
      'bullseye': 50,
      'outer bull': 25,
      'double bull': 50,
    });
  });

  group('sums', () {
    understands({
      'forty plus twelve': 52,
      '40 plus 12': 52,
      '40 + 12': 52,
      '40+12': 52,
      '40 plus 12 equals 52': 52,
      'forty and twelve': 52,
      'forty twelve': 52,
      '4012': 52,
      'twenty, twenty, five': 45,
      '20 20 5': 45,
      'twenty twenty one': 41,
      '20 miss 5': 25,
      'sixty sixty sixty': 180,
      '606060': 180,
      'twenty plus one plus five': 26,
      'one plus forty': 41,
    });
  });

  group('doubles and triples', () {
    understands({
      'double sixteen': 32,
      'triple 20': 60,
      'treble twenty': 60,
      'trouble 20': 60,
      'T20': 60,
      't20 t20 d20': 160,
      'triple twenty plus twelve': 72,
      'triple twenty five': 65,
      'triple 2012': 72,
      'double twenty double ten': 60,
      'three twenties': 60,
      '3 20s': 60,
      'two triple twenties': 120,
      '2 triple 20s plus 5': 125,
      'three times twenty': 60,
      '3x20': 60,
      'single twenty': 20,
    });
  });

  group('common mishearings', () {
    understands({
      'Trible nineteen.': 57,
      'travel nineteen': 57,
      'Out of bull': 25,
      'outer bowl': 25,
      'Bill': 50,
      'mess': 0,
      'Bullsey.': 50,
      'twenty plus bulls high': 70,
      'No school.': 0,
    });
    test('of undo and bust', () {
      expect(parseVoiceCommand(['Andu']), isA<UndoCommand>());
      expect(parseVoiceCommand(['bus']), isA<BustCommand>());
    });
  });

  group('refuses what it isn\'t sure of', () {
    understands({
      'pass me the ball': null,
      'travel to nairobi': null,
      '': null,
      'hello': null,
      'pass me the darts': null,
      'forty plus banana': null,
      'plus': null,
      '181': null,
      '179': null,
      '163': null,
      '500': null,
      '9999': null,
      '100 plus 100': null,
      'triple 45': null,
      'double': null,
    });
  });

  test('shows its working', () {
    final command = parseVoiceCommand(['triple twenty plus twelve']) as ScoreCommand;
    expect(command.working, 'triple 20 + 12');
    expect((parseVoiceCommand(['miss']) as ScoreCommand).working, 'Miss');
  });

  test('falls back to the phone\'s next guess', () {
    final command = parseVoiceCommand(['sick steve', '60 plus 5']);
    expect((command as ScoreCommand).total, 65);
  });

  test('understands undo and bust', () {
    expect(parseVoiceCommand(['Undo']), isA<UndoCommand>());
    expect(parseVoiceCommand(['go back']), isA<UndoCommand>());
    expect(parseVoiceCommand(['bust']), isA<BustCommand>());
  });

  test('every quick-score button can be spoken', () {
    for (final n in [26, 41, 45, 60, 81, 85, 100, 140, 180]) {
      expect(score('$n'), n);
    }
  });
}
