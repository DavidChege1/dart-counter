import 'package:flutter/material.dart';

import '../logic/turn_stats.dart';
import '../models/game_record.dart';

/// One player's result and stats for a finished game.
class PlayerResultCard extends StatelessWidget {
  final PlayerResult player;

  const PlayerResultCard({super.key, required this.player});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = TurnStats.from(player);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    player.name,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  player.isWinner ? 'Won' : '${player.finalScore} left',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: player.isWinner
                        ? theme.colorScheme.tertiary
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Text('Average: ${stats.average.toStringAsFixed(1)}'),
                Text('Best turn: ${stats.highest}'),
                Text('180s: ${stats.count180s}'),
                Text('100+: ${stats.countTons}'),
                Text('Busts: ${player.bustCount}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
