import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../logic/checkout_calculator.dart';
import '../logic/ui_scale.dart';
import '../models/game.dart';
import '../state/game_provider.dart';
import '../widgets/checkout_display.dart';
import '../widgets/player_score_tile.dart';
import '../widgets/score_keypad.dart';

class ScoringScreen extends StatefulWidget {
  const ScoringScreen({super.key});

  @override
  State<ScoringScreen> createState() => _ScoringScreenState();
}

class _ScoringScreenState extends State<ScoringScreen> {
  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _handleSubmit(int scored) async {
    final notifier = context.read<GameNotifier>();
    var result = notifier.applyTurnScore(scored);

    if (result.needsDoubleInConfirmation) {
      final hitDouble = await _askDoubleIn();
      if (!mounted) return;
      result = notifier.confirmDoubleIn(hitDouble);
    }

    if (result.needsDoubleConfirmation) {
      final finishedOnDouble = await _askDoubleOut();
      if (!mounted) return;
      result = notifier.confirmCheckout(finishedOnDouble);
    }

    _showResultFeedback(result);
  }

  Future<bool> _askDoubleIn() async {
    final answer = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Hit a double?'),
        content: const Text('Under double-in, none of this turn\'s points count until you hit a double.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Yes')),
        ],
      ),
    );
    return answer ?? false;
  }

  Future<bool> _askDoubleOut() async {
    final answer = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Finished on a double?'),
        content: const Text('A leg can only be won by landing the last dart on a double.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Yes')),
        ],
      ),
    );
    return answer ?? false;
  }

  void _showResultFeedback(TurnResult result) {
    if (!mounted) return;
    if (result.isBust) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bust!')));
    } else if (result.isCheckout) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Checkout!')));
    }
  }

  bool _canSkipTo(DartGame game, int index) {
    return !game.isGameOver &&
        !game.awaitingCheckoutConfirmation &&
        !game.awaitingDoubleInConfirmation &&
        index != game.currentPlayerIndex;
  }

  void _handleNewGame() {
    context.read<GameNotifier>().endGame();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final notifier = context.watch<GameNotifier>();
    final game = notifier.game;
    if (game == null) return const SizedBox.shrink();

    return Scaffold(
      appBar: AppBar(
        title: Text(game.mode == GameMode.x501 ? '501' : '301'),
        actions: [
          IconButton(
            onPressed: game.isGameOver ? null : () => notifier.undoLastTurn(),
            icon: const Icon(Icons.undo),
            tooltip: 'Undo last turn',
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 2.6 / scaleForPlayerCount(game.players.length),
                children: [
                  for (var i = 0; i < game.players.length; i++)
                    PlayerScoreTile(
                      name: game.players[i].name,
                      score: game.players[i].score,
                      isActive: !game.isGameOver && i == game.currentPlayerIndex,
                      playerCount: game.players.length,
                      needsToOpen: game.doubleIn && !game.players[i].hasOpened,
                      onTap: _canSkipTo(game, i) ? () => notifier.skipToPlayer(i) : null,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // GridView/Wrap below need a bounded width to lay out,
                    // which FittedBox alone won't give them (it measures its
                    // child under unbounded constraints) — so pin the width
                    // explicitly to what's actually available here, and let
                    // FittedBox only shrink it if it's too tall to fit.
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: constraints.maxWidth,
                        child: game.isGameOver
                            ? _GameOverPanel(winnerName: game.winner.name, onNewGame: _handleNewGame)
                            : _ActiveTurnPanel(game: game, onSubmit: _handleSubmit),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveTurnPanel extends StatelessWidget {
  final DartGame game;
  final ValueChanged<int> onSubmit;

  const _ActiveTurnPanel({required this.game, required this.onSubmit});

  @override
  Widget build(BuildContext context) {
    final needsToOpen = game.doubleIn && !game.currentPlayer.hasOpened;
    final suggestion = CheckoutCalculator.suggest(game.currentPlayer.score);
    final canSubmit = !game.awaitingCheckoutConfirmation && !game.awaitingDoubleInConfirmation;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        Text('${game.currentPlayer.score}', style: Theme.of(context).textTheme.displayLarge),
        if (needsToOpen)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Needs a double to open',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          )
        else
          CheckoutDisplay(
            suggestion: suggestion,
            onTap: canSubmit ? () => onSubmit(game.currentPlayer.score) : null,
          ),
        const SizedBox(height: 16),
        if (game.awaitingCheckoutConfirmation || game.awaitingDoubleInConfirmation)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Waiting for confirmation...'),
          )
        else
          ScoreKeypad(onSubmit: onSubmit, playerCount: game.players.length),
      ],
    );
  }
}

class _GameOverPanel extends StatelessWidget {
  final String winnerName;
  final VoidCallback onNewGame;

  const _GameOverPanel({required this.winnerName, required this.onNewGame});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$winnerName wins!', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 24),
          FilledButton(onPressed: onNewGame, child: const Text('New Game')),
        ],
      ),
    );
  }
}
