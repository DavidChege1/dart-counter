import 'package:flutter/material.dart';

/// Numeric keypad for entering a turn's total score (0-180), plus quick
/// buttons for the most common turn totals.
class ScoreKeypad extends StatefulWidget {
  final ValueChanged<int> onSubmit;

  const ScoreKeypad({super.key, required this.onSubmit});

  @override
  State<ScoreKeypad> createState() => _ScoreKeypadState();
}

class _ScoreKeypadState extends State<ScoreKeypad> {
  static const _quickEntries = [26, 41, 45, 60, 81, 85, 100, 140, 180];

  String _input = '';

  void _appendDigit(String digit) {
    if (_input.length >= 3) return;
    final next = _input + digit;
    if (int.parse(next) > 180) return;
    setState(() => _input = next);
  }

  void _backspace() {
    if (_input.isEmpty) return;
    setState(() => _input = _input.substring(0, _input.length - 1));
  }

  void _setQuickEntry(int value) => setState(() => _input = '$value');

  void _submit() {
    final value = int.tryParse(_input) ?? 0;
    setState(() => _input = '');
    widget.onSubmit(value);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_input.isEmpty ? '0' : _input, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in _quickEntries)
              OutlinedButton(
                onPressed: () => _setQuickEntry(value),
                child: Text('$value'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          crossAxisCount: 3,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2,
          children: [
            for (final digit in const ['1', '2', '3', '4', '5', '6', '7', '8', '9'])
              _KeypadButton(label: digit, onPressed: () => _appendDigit(digit)),
            IconButton(onPressed: _backspace, icon: const Icon(Icons.backspace_outlined)),
            _KeypadButton(label: '0', onPressed: () => _appendDigit('0')),
            FilledButton(onPressed: _submit, child: const Text('Enter')),
          ],
        ),
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _KeypadButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      child: Text(label, style: const TextStyle(fontSize: 22)),
    );
  }
}
