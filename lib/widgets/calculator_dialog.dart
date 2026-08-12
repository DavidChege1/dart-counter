import 'package:flutter/material.dart';

import '../logic/expression_evaluator.dart';

/// Opens the calculator popup and returns the confirmed total (rounded to
/// the nearest int, clamped to a valid turn score), or null if dismissed.
Future<int?> showCalculatorDialog(BuildContext context) {
  return showDialog<int>(context: context, builder: (_) => const _CalculatorDialog());
}

class _CalculatorDialog extends StatefulWidget {
  const _CalculatorDialog();

  @override
  State<_CalculatorDialog> createState() => _CalculatorDialogState();
}

class _CalculatorDialogState extends State<_CalculatorDialog> {
  String _expression = '';

  double? get _preview =>
      _expression.isEmpty ? null : evaluateExpression(_expression);

  void _append(String token) {
    setState(() => _expression += token);
  }

  void _backspace() {
    if (_expression.isEmpty) return;
    setState(() => _expression = _expression.substring(0, _expression.length - 1));
  }

  void _clear() {
    setState(() => _expression = '');
  }

  void _useTotal() {
    final value = _preview;
    if (value == null) return;
    final total = value.round().clamp(0, 180);
    Navigator.of(context).pop(total);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _preview;
    return AlertDialog(
      title: const Text('Calculator'),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                _expression.isEmpty ? '0' : _expression,
                style: theme.textTheme.headlineSmall,
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                preview == null ? ' ' : '= ${preview.round()}',
                style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final op in const ['+', '−', '×', '÷'])
                  OutlinedButton(
                    onPressed: () => _append(op == '−' ? '-' : op),
                    child: Text(op),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            GridView.count(
              shrinkWrap: true,
              crossAxisCount: 3,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.6,
              children: [
                for (final digit in const ['1', '2', '3', '4', '5', '6', '7', '8', '9'])
                  _CalcButton(label: digit, onPressed: () => _append(digit)),
                _CalcButton(label: 'C', onPressed: _clear),
                _CalcButton(label: '0', onPressed: () => _append('0')),
                IconButton(onPressed: _backspace, icon: const Icon(Icons.backspace_outlined)),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: preview == null ? null : _useTotal,
          child: const Text('Use total'),
        ),
      ],
    );
  }
}

class _CalcButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _CalcButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      child: Text(label, style: const TextStyle(fontSize: 18)),
    );
  }
}
