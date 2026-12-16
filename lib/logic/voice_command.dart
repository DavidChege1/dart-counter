import 'dart_values.dart';

/// What a player asked for out loud.
sealed class VoiceCommand {
  const VoiceCommand();
}

/// A turn's total. [working] shows how it was understood, such as
/// "triple 20 + 12", so a mishearing is easy to spot.
class ScoreCommand extends VoiceCommand {
  final int total;
  final String working;

  const ScoreCommand(this.total, this.working);
}

class BustCommand extends VoiceCommand {
  const BustCommand();
}

class UndoCommand extends VoiceCommand {
  const UndoCommand();
}

/// Every total that up to three darts can make. Leaves out 163, 179 and the
/// other impossible ones, which are always a mishearing.
final Set<int> possibleTurnTotals = () {
  final darts = [0, ...allDartValuesDescending];
  return {
    for (final a in darts)
      for (final b in darts)
        for (final c in darts) a + b + c,
  };
}();

/// Takes the phone's guesses at what was said, best first, and returns the
/// first one that makes sense as a command. Null if none do.
VoiceCommand? parseVoiceCommand(List<String> guesses) {
  for (final guess in guesses) {
    final command = _parseOne(guess);
    if (command != null) return command;
  }
  return null;
}

// Includes common mishearings of the same words.
const _undo = {'undo', 'undue', 'andu', 'undoo', 'on do', 'undo that', 'undo last', 'undo last turn', 'go back'};
const _bust = {'bust', 'bus', 'fust', 'busted', 'burst', 'bust it', 'i bust', 'its bust'};

VoiceCommand? _parseOne(String heard) {
  final text = _normalize(heard);
  if (_undo.contains(text)) return const UndoCommand();
  if (_bust.contains(text)) return const BustCommand();

  final items = _ScoreParser(text.split(' ').where((w) => w.isNotEmpty).toList()).parse();
  if (items == null) return null;
  final total = items.fold(0, (sum, item) => sum + item.value);
  if (!possibleTurnTotals.contains(total)) return null;
  return ScoreCommand(total, total == 0 ? 'Miss' : items.map((i) => i.label).join(' + '));
}

/// Lowercase words and numbers separated by single spaces.
String _normalize(String heard) => heard
    .toLowerCase()
    .replaceAll(RegExp("['’]"), '')
    // "one forty" often comes back as a time of day.
    .replaceAllMapped(RegExp(r'\b1:([1-8]\d)\b'), (m) => '1${m[1]}')
    .replaceAll('+', ' plus ')
    .replaceAll(RegExp(r'[×*]'), ' times ')
    .replaceAll('=', ' equals ')
    // "t20", "d16", "3x20", "40plus"
    .replaceAll(RegExp(r'(?<=[a-z])(?=\d)|(?<=\d)(?=[a-z])'), ' ')
    // Rejoin plurals such as "20 s" that the line above split.
    .replaceAllMapped(RegExp(r'(\d) s\b'), (m) => '${m[1]}s')
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .replaceAll(RegExp(r'\b(outer|out of) (bull|ball|bowl|bill)\b'), 'outer bull')
    .replaceAll(RegExp(r'\b(ball|bowl|bill)\b'), 'bull')
    .replaceAll(RegExp(r'\b(bullsey|bullse|bulls high)\b'), 'bullseye')
    .replaceAll(RegExp(r'\bno school\b'), 'no score')
    .trim();

class _Item {
  final int value;
  final String label;

  const _Item(this.value, this.label);
}

class _ScoreParser {
  final List<String> _words;
  int _pos = 0;

  _ScoreParser(this._words);

  /// Words that carry no score. Anything not known here or below makes the
  /// whole phrase unclear, which is safer than scoring half of it.
  static const _filler = {
    'a', 'i', 'got', 'hit', 'scored', 'score', 'its', 'thats', 'um', 'uh', 'then',
    'plus', 'and', 'point', 'points', 'single', 's',
  };

  static const _misses = {'miss', 'missed', 'zero', 'nothing', 'nil', 'none', '0', 'mess'};

  static const _units = {
    'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5,
    'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10,
    'eleven': 11, 'twelve': 12, 'thirteen': 13, 'fourteen': 14, 'fifteen': 15,
    'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19,
    // Commonly misheard.
    'won': 1, 'to': 2, 'too': 2, 'tree': 3, 'for': 4, 'ate': 8,
  };

  static const _tens = {
    'twenty': 20, 'thirty': 30, 'forty': 40, 'fourty': 40, 'fifty': 50,
    'sixty': 60, 'seventy': 70, 'eighty': 80, 'ninety': 90,
  };

  static const _multipliers = {
    'double': 2, 'd': 2,
    'triple': 3, 'treble': 3, 'trouble': 3, 't': 3,
    // Commonly misheard.
    'trible': 3, 'tribal': 3, 'trebal': 3, 'trebull': 3, 'travel': 3,
  };

  bool get _atEnd => _pos >= _words.length;
  String? get _word => _atEnd ? null : _words[_pos];
  String? _peek(int ahead) => _pos + ahead < _words.length ? _words[_pos + ahead] : null;

  List<_Item>? parse() {
    final wholeCall = _parseShortHundred();
    if (wholeCall != null) return [_Item(wholeCall, '$wholeCall')];

    final items = <_Item>[];
    while (!_atEnd) {
      final word = _word!;
      // "40 plus 12 equals 52": the sum has already been given.
      if (word == 'equals' || word == 'makes') break;
      if (_filler.contains(word)) {
        _pos++;
        continue;
      }
      final next = _parseItem();
      if (next == null) return null;
      items.addAll(next);
    }
    return items.isEmpty ? null : items;
  }

  /// "one forty" and "one eighty", the usual way to call 140 and 180.
  int? _parseShortHundred() {
    if (_words.length < 2 || !{'one', '1', 'won'}.contains(_words.first)) return null;
    _pos = 1;
    final rest = _parseNumber();
    final matched = _atEnd && rest != null && rest >= 10 && rest <= 80;
    _pos = 0;
    return matched ? 100 + rest : null;
  }

  List<_Item>? _parseItem() {
    final word = _word!;

    if (_misses.contains(word) || (word == 'no' && _peek(1) == 'score')) {
      _pos += word == 'no' ? 2 : 1;
      return const [_Item(0, 'miss')];
    }
    if (word == 'ton' || word == 'tonne') {
      _pos++;
      return const [_Item(100, '100')];
    }
    if (word == 'outer' && {'bull', 'bulls', 'bullseye'}.contains(_peek(1))) {
      _pos += 2;
      return const [_Item(25, 'outer bull')];
    }
    if (word == 'bullseye' || word == 'bull') {
      _pos++;
      if (_word == 'eye') _pos++;
      return const [_Item(50, 'bull')];
    }
    if (word == 'bulls' && _peek(1) == 'eye') {
      _pos += 2;
      return const [_Item(50, 'bull')];
    }

    final repeated = _parseRepeated();
    if (repeated != null) return repeated;

    final multiplier = _multipliers[word];
    if (multiplier != null) {
      _pos++;
      return _parseMultiplied(multiplier);
    }

    final start = _pos;
    final number = _parseNumber();
    if (number == null) return null;
    if (_word == 'times' || _word == 'x') {
      _pos++;
      final other = _parseNumber();
      return other == null ? null : [_Item(number * other, '$number × $other')];
    }
    // Darts said without a pause can come back as one number: "4012", "202020".
    final digits = _words[start];
    if (_pos == start + 1 && number > 180 && (digits.length == 4 || digits.length == 6)) {
      final darts = [
        for (var i = 0; i < digits.length; i += 2) int.parse(digits.substring(i, i + 2)),
      ];
      return darts.every(allDartValuesDescending.contains) ? [for (final d in darts) _plain(d)] : null;
    }
    return [_plain(number)];
  }

  /// "three twenties", "two triple twenties".
  List<_Item>? _parseRepeated() {
    final count = int.tryParse(_word!) ?? _units[_word];
    if (count != 2 && count != 3) return null;
    final multiplier = _multipliers[_peek(1)];
    final number = _plural(_peek(multiplier == null ? 1 : 2));
    if (number == null) return null;
    _pos += multiplier == null ? 2 : 3;
    final dart = _Item(
      number * (multiplier ?? 1),
      multiplier == null ? '$number' : '${_name(multiplier)} $number',
    );
    return List.filled(count!, dart);
  }

  static int? _plural(String? word) {
    if (word == null || !word.endsWith('s') || word.length < 2) return null;
    final stem = word.substring(0, word.length - 1);
    final number =
        int.tryParse(stem) ??
        _units[stem] ??
        (stem.endsWith('ie') ? _tens['${stem.substring(0, stem.length - 2)}y'] : null) ??
        (word == 'sixes' ? 6 : null);
    return number != null && number >= 1 && number <= 20 ? number : null;
  }

  List<_Item>? _parseMultiplied(int multiplier) {
    if (multiplier == 2 && {'bull', 'bullseye', 'bulls'}.contains(_word)) {
      _pos++;
      if (_word == 'eye') _pos++;
      return const [_Item(50, 'bull')];
    }
    final number = _parseNumber();
    if (number == null || number < 1) return null;
    if (number <= 20) return [_Item(number * multiplier, '${_name(multiplier)} $number')];

    // Only 1 to 20 can be doubled or tripled, so "triple twenty five" is
    // triple 20 and a 5, and "triple 2012" is triple 20 and a 12.
    final digits = '$number';
    final first = int.parse(digits.substring(0, 2));
    final rest = digits.length > 2 ? digits.substring(2) : digits.substring(1);
    final second = int.parse(rest);
    final dart = digits.length > 2 ? first : number - second;
    if (dart < 10 || dart > 20 || !allDartValuesDescending.contains(second)) return null;
    return [_Item(dart * multiplier, '${_name(multiplier)} $dart'), _plain(second)];
  }

  /// One number in digits or words, up to "one hundred and eighty".
  int? _parseNumber() {
    final word = _word;
    if (word == null) return null;

    var value = int.tryParse(word);
    if (value != null) {
      _pos++;
      if (value == 1 && _word == 'hundred') return _parseAfterHundred();
      return value;
    }
    if (word == 'hundred') return _parseAfterHundred();
    if ((word == 'one' || word == 'a' || word == 'won') && _peek(1) == 'hundred') {
      _pos++;
      return _parseAfterHundred();
    }
    return _parseBelowHundred();
  }

  int _parseAfterHundred() {
    _pos++; // "hundred"
    final start = _pos;
    if (_word == 'and') _pos++;
    final rest = int.tryParse(_word ?? '');
    if (rest != null && rest < 100) {
      _pos++;
      return 100 + rest;
    }
    final words = _parseBelowHundred();
    if (words == null) _pos = start;
    return 100 + (words ?? 0);
  }

  int? _parseBelowHundred() {
    final tens = _tens[_word];
    if (tens != null) {
      _pos++;
      final unit = _units[_word];
      // "to" and "for" are more likely just words here than 2 and 4.
      if (unit != null && unit < 10 && _word != 'to' && _word != 'for') {
        _pos++;
        return tens + unit;
      }
      return tens;
    }
    final unit = _units[_word];
    if (unit != null) _pos++;
    return unit;
  }

  static _Item _plain(int value) => _Item(value, '$value');

  static String _name(int multiplier) => multiplier == 2 ? 'double' : 'triple';
}
