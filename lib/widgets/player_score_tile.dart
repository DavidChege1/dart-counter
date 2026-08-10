import 'package:flutter/material.dart';

class PlayerScoreTile extends StatelessWidget {
  final String name;
  final int score;
  final bool isActive;
  final bool needsToOpen;

  const PlayerScoreTile({
    super.key,
    required this.name,
    required this.score,
    required this.isActive,
    this.needsToOpen = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
      decoration: BoxDecoration(
        color: isActive ? theme.colorScheme.primaryContainer : null,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              if (needsToOpen) ...[
                const SizedBox(width: 6),
                Icon(Icons.lock_outline, size: 16, color: theme.colorScheme.error),
              ],
            ],
          ),
          Text(
            '$score',
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
