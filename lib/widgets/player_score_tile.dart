import 'package:flutter/material.dart';

import '../logic/ui_scale.dart';

class PlayerScoreTile extends StatelessWidget {
  final String name;
  final int score;
  final bool isActive;
  final int playerCount;
  final bool needsToOpen;

  /// When set, tapping the tile jumps the game straight to this player,
  /// recording a miss for anyone skipped over. Null disables the tap (e.g.
  /// for the already-active player, or mid-confirmation).
  final VoidCallback? onTap;

  const PlayerScoreTile({
    super.key,
    required this.name,
    required this.score,
    required this.isActive,
    required this.playerCount,
    this.needsToOpen = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scale = scaleForPlayerCount(playerCount);
    final nameSize = (theme.textTheme.titleMedium?.fontSize ?? 16) * scale;
    final scoreSize = (theme.textTheme.titleLarge?.fontSize ?? 22) * scale;

    final textColor = isActive ? theme.colorScheme.onPrimaryContainer : theme.colorScheme.onSurface;

    return Material(
      color: isActive ? theme.colorScheme.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 10 * scale, horizontal: 14 * scale),
          decoration: BoxDecoration(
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
                          color: textColor,
                          fontSize: nameSize,
                          fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ),
                    if (needsToOpen) ...[
                      SizedBox(width: 6 * scale),
                      Icon(Icons.lock_outline, size: 16 * scale, color: textColor),
                    ],
                  ],
                ),
              ),
              Text(
                '$score',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: textColor,
                  fontSize: scoreSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
