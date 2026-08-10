import 'package:flutter/material.dart';

import '../logic/checkout_calculator.dart';

class CheckoutDisplay extends StatelessWidget {
  final CheckoutSuggestion suggestion;

  const CheckoutDisplay({super.key, required this.suggestion});

  @override
  Widget build(BuildContext context) {
    if (!suggestion.isPossible) return const SizedBox(height: 24);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'Checkout: ${suggestion.darts.join('  ')}',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
