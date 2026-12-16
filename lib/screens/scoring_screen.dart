import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../logic/checkout_calculator.dart';
import '../logic/ui_scale.dart';
import '../logic/voice_command.dart';
import '../models/game.dart';
import '../state/game_provider.dart';
import '../state/voice_choice.dart';
import '../widgets/checkout_display.dart';
import '../widgets/player_score_tile.dart';
import '../widgets/score_keypad.dart';
import '../widgets/voice_sheet.dart';
import 'game_over_screen.dart';

class ScoringScreen extends StatefulWidget {
  const ScoringScreen({super.key});

  @override
  State<ScoringScreen> createState() => _ScoringScreenState();
}

class _ScoringScreenState extends State<ScoringScreen> {
  @override
  void initState() {
    super.initState();
    _keepScreenOn(true);
    context.read<VoiceChoice>().prepare();
  }

  @override
  void dispose() {
    _keepScreenOn(false);
    super.dispose();
  }

  /// A nicety the device may refuse, so a refusal never disturbs the game.
  Future<void> _keepScreenOn(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      debugPrint('Could not change keeping the screen on: $e');
    }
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

  Future<void> _handleVoice() async {
    final notifier = context.read<GameNotifier>();
    final player = notifier.game!.currentPlayer;
    final command = await showVoiceSheet(
      context,
      voice: context.read<VoiceChoice>(),
      playerName: player.name,
      score: player.score,
    );
    if (!mounted) return;
    switch (command) {
      case ScoreCommand(:final total):
        await _handleSubmit(total);
      case BustCommand():
        _showResultFeedback(notifier.bustTurn());
      case UndoCommand():
        notifier.undoLastTurn();
      case null:
        break;
    }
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
      // Short, because it covers the bottom of the keypad.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bust!'), duration: Duration(milliseconds: 1500)),
      );
    }
  }

  bool _canSkipTo(DartGame game, int index) {
    return !game.awaitingCheckoutConfirmation &&
        !game.awaitingDoubleInConfirmation &&
        index != game.currentPlayerIndex;
  }

  Future<void> _confirmLeave() async {
    final navigator = Navigator.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this game?'),
        content: const Text('You can continue it from the start screen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep playing'),
          ),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Leave')),
        ],
      ),
    );
    if (leave == true) navigator.pop();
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

    if (game.isGameOver) {
      return GameOverScreen(
        game: game,
        onRematch: notifier.rematch,
        onNewGame: _handleNewGame,
        onUndo: notifier.undoLastTurn,
      );
    }

    return PopScope(
      canPop: !game.hasStarted,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: _buildGame(context, notifier, game),
    );
  }

  Widget _buildGame(BuildContext context, GameNotifier notifier, DartGame game) {
    return Scaffold(
      appBar: AppBar(
        title: Text(game.mode.label),
        actions: [
          IconButton(
            onPressed: notifier.undoLastTurn,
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
                      isActive: i == game.currentPlayerIndex,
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
                        child: _ActiveTurnPanel(
                          game: game,
                          onSubmit: _handleSubmit,
                          onVoice: _handleVoice,
                        ),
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
  final VoidCallback onVoice;

  const _ActiveTurnPanel({required this.game, required this.onSubmit, required this.onVoice});

  @override
  Widget build(BuildContext context) {
    final needsToOpen = game.doubleIn && !game.currentPlayer.hasOpened;
    final suggestion = CheckoutCalculator.suggest(game.currentPlayer.score);
    final canSubmit = !game.awaitingCheckoutConfirmation && !game.awaitingDoubleInConfirmation;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: double.infinity,
              child: Text(
                '${game.currentPlayer.score}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.displayLarge,
              ),
            ),
            if (canSubmit)
              Align(
                alignment: Alignment.centerRight,
                child: IconButton.filledTonal(
                  onPressed: onVoice,
                  icon: const Icon(Icons.mic),
                  iconSize: 32,
                  padding: const EdgeInsets.all(14),
                  tooltip: 'Say your score',
                ),
              ),
          ],
        ),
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
