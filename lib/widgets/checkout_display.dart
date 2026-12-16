import 'package:flutter/material.dart';

import '../logic/checkout_calculator.dart';

/// Shows the suggested finishing darts for the current remaining score.
/// When [onTap] is given, tapping it submits that exact score as the
/// turn's total — a one-tap checkout when the player actually hits it.
class CheckoutDisplay extends StatelessWidget {
  final CheckoutSuggestion suggestion;
  final VoidCallback? onTap;

  const CheckoutDisplay({super.key, required this.suggestion, this.onTap});

  @override
  Widget build(BuildContext context) {
    if (!suggestion.isPossible) return const SizedBox(height: 24);
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(20);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Material(
        color: theme.colorScheme.tertiaryContainer,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              'Checkout: ${suggestion.darts.join('  ')}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onTertiaryContainer,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
