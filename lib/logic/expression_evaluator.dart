/// Evaluates a simple arithmetic expression typed into the calculator
/// popup — digits, decimals, and `+ - * /` with standard precedence.
/// Returns null for anything malformed (unbalanced operators, empty input,
/// division by zero) rather than throwing, so the UI can just show a blank
/// preview while the user is still typing.
double? evaluateExpression(String expr) {
  final parser = _Parser(expr);
  final result = parser._parseExpression();
  if (result == null || !parser._isAtEnd) return null;
  return result;
}

class _Parser {
  final String _text;
  int _pos = 0;

  _Parser(this._text);

  bool get _isAtEnd => _pos >= _text.length;

  void _skipSpaces() {
    while (!_isAtEnd && _text[_pos] == ' ') {
      _pos++;
    }
  }

  double? _parseExpression() {
    var value = _parseTerm();
    if (value == null) return null;

    while (true) {
      _skipSpaces();
      if (_isAtEnd) break;
      final op = _text[_pos];
      if (op != '+' && op != '-') break;
      _pos++;
      final rhs = _parseTerm();
      if (rhs == null) return null;
      value = op == '+' ? value! + rhs : value! - rhs;
    }
    return value;
  }

  double? _parseTerm() {
    var value = _parseFactor();
    if (value == null) return null;

    while (true) {
      _skipSpaces();
      if (_isAtEnd) break;
      final op = _text[_pos];
      if (op != '*' && op != '/' && op != '×' && op != '÷') break;
      _pos++;
      final rhs = _parseFactor();
      if (rhs == null) return null;
      if ((op == '/' || op == '÷')) {
        if (rhs == 0) return null;
        value = value! / rhs;
      } else {
        value = value! * rhs;
      }
    }
    return value;
  }

  double? _parseFactor() {
    _skipSpaces();
    if (_isAtEnd) return null;

    final start = _pos;
    var sawDigit = false;
    var sawDot = false;
    while (!_isAtEnd) {
      final c = _text[_pos];
      if (c == '.') {
        if (sawDot) break;
        sawDot = true;
        _pos++;
      } else if (c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57) {
        sawDigit = true;
        _pos++;
      } else {
        break;
      }
    }
    if (!sawDigit) {
      _pos = start;
      return null;
    }
    return double.tryParse(_text.substring(start, _pos));
  }
}
