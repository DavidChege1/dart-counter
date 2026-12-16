import 'package:flutter/material.dart';

import '../logic/ui_scale.dart';
import 'calculator_dialog.dart';

/// Scoring entry for a turn. Quick-score buttons submit the moment they're
/// tapped, since most turns land on one of them — the digit grid below is
/// a manual fallback for anything else, and still needs Enter so a typo
/// can be fixed before it counts.
class ScoreKeypad extends StatefulWidget {
  final ValueChanged<int> onSubmit;
  final int playerCount;

  const ScoreKeypad({super.key, required this.onSubmit, required this.playerCount});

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

  void _submit() {
    final value = int.tryParse(_input) ?? 0;
    setState(() => _input = '');
    widget.onSubmit(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scale = scaleForPlayerCount(widget.playerCount);
    final quickFontSize = 17 * scale;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10 * scale,
          runSpacing: 10 * scale,
          children: [
            OutlinedButton(
              onPressed: () => widget.onSubmit(0),
              style: OutlinedButton.styleFrom(
                minimumSize: Size(72 * scale, 52 * scale),
                textStyle: TextStyle(fontSize: quickFontSize),
                foregroundColor: theme.colorScheme.onSurface,
              ),
              child: const Text('Miss'),
            ),
            for (final value in _quickEntries)
              FilledButton(
                onPressed: () => widget.onSubmit(value),
                style: FilledButton.styleFrom(
                  // Quiet, so the red stays on whose turn it is.
                  backgroundColor: theme.colorScheme.secondaryContainer,
                  foregroundColor: theme.colorScheme.onSecondaryContainer,
                  minimumSize: Size(64 * scale, 52 * scale),
                  textStyle: TextStyle(fontSize: quickFontSize),
                ),
                child: Text('$value'),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                'Or enter a different score',
                style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.outline),
              ),
            ),
            IconButton(
              onPressed: () async {
                final result = await showCalculatorDialog(context);
                if (result != null) setState(() => _input = result.toString());
              },
              icon: const Icon(Icons.calculate_outlined),
              tooltip: 'Calculator',
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(_input.isEmpty ? '0' : _input, style: theme.textTheme.headlineSmall),
        GridView.count(
          shrinkWrap: true,
          crossAxisCount: 3,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.4,
          children: [
            for (final digit in const ['1', '2', '3', '4', '5', '6', '7', '8', '9'])
              _DigitButton(label: digit, onPressed: () => _appendDigit(digit)),
            IconButton(onPressed: _backspace, icon: const Icon(Icons.backspace_outlined)),
            _DigitButton(label: '0', onPressed: () => _appendDigit('0')),
            FilledButton(onPressed: _submit, child: const Text('Enter')),
          ],
        ),
      ],
    );
  }
}

class _DigitButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _DigitButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface),
      child: Text(label, style: const TextStyle(fontSize: 20)),
    );
  }
}
