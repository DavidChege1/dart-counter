import 'package:flutter/material.dart';

import '../models/game.dart';
import '../models/game_record.dart';
import '../widgets/confetti.dart';
import '../widgets/player_result_card.dart';

class GameOverScreen extends StatelessWidget {
  final DartGame game;
  final VoidCallback onRematch;
  final VoidCallback onNewGame;

  /// Takes back the winning turn, for a win confirmed by mistake.
  final VoidCallback onUndo;

  const GameOverScreen({
    super.key,
    required this.game,
    required this.onRematch,
    required this.onNewGame,
    required this.onUndo,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Winner first, then whoever was closest to finishing.
    final results = game.players.map(PlayerResult.fromPlayer).toList()
      ..sort((a, b) => a.finalScore.compareTo(b.finalScore));

    return Scaffold(
      body: Confetti(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.4, end: 1),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.elasticOut,
                      builder: (context, scale, child) =>
                          Transform.scale(scale: scale, child: child),
                      child: const Icon(Icons.emoji_events, size: 112, color: Colors.amber),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${game.winner.name} wins!',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 24),
                    for (final result in results) PlayerResultCard(player: result),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      // See GameNotifier.rematch.
                      '${game.players[1].name} throws first in the rematch',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: onRematch,
                      icon: const Icon(Icons.replay),
                      label: const Text('Rematch'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(onPressed: onNewGame, child: const Text('New game')),
                    TextButton.icon(
                      onPressed: onUndo,
                      icon: const Icon(Icons.undo),
                      label: const Text('Undo this win'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
