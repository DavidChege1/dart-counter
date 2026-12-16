import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/game.dart';
import '../state/game_provider.dart';

/// Asks before an unfinished game is thrown away.
Future<bool> confirmDiscard(BuildContext context) async {
  final discard = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Discard the unfinished game?'),
      content: const Text('Its scores can\'t be brought back.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Keep it')),
        TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Discard')),
      ],
    ),
  );
  return discard ?? false;
}

/// Offers to go on with a game that was left or cut short. Takes up no space
/// when there isn't one.
class UnfinishedGameCard extends StatelessWidget {
  final VoidCallback onContinue;

  const UnfinishedGameCard({super.key, required this.onContinue});

  @override
  Widget build(BuildContext context) {
    final notifier = context.watch<GameNotifier>();
    final game = notifier.unfinished;
    if (game == null) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Unfinished ${game.mode.label} game',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text([for (final p in game.players) '${p.name}: ${p.score}'].join(' · ')),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(onPressed: onContinue, child: const Text('Continue')),
                TextButton(
                  onPressed: () async {
                    if (await confirmDiscard(context)) notifier.endGame();
                  },
                  child: const Text('Discard'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
