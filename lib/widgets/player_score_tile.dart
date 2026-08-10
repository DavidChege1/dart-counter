import 'package:flutter/material.dart';

import '../logic/ui_scale.dart';

class PlayerScoreTile extends StatelessWidget {
  final String name;
  final int score;
  final bool isActive;
  final int playerCount;
  final bool needsToOpen;

  const PlayerScoreTile({
    super.key,
    required this.name,
    required this.score,
    required this.isActive,
    required this.playerCount,
    this.needsToOpen = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scale = scaleForPlayerCount(playerCount);
    final nameSize = (theme.textTheme.titleMedium?.fontSize ?? 16) * scale;
    final scoreSize = (theme.textTheme.titleLarge?.fontSize ?? 22) * scale;

    return Container(
      padding: EdgeInsets.symmetric(vertical: 10 * scale, horizontal: 14 * scale),
      decoration: BoxDecoration(
        color: isActive ? theme.colorScheme.primaryContainer : null,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: nameSize,
                      fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
                if (needsToOpen) ...[
                  SizedBox(width: 6 * scale),
                  Icon(Icons.lock_outline, size: 16 * scale, color: theme.colorScheme.error),
                ],
              ],
            ),
          ),
          Text(
            '$score',
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: scoreSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
