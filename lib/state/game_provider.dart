import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/game.dart';
import '../models/game_record.dart';
import 'history_store.dart';
import 'unfinished_game_repository.dart';

/// Thin Flutter-aware wrapper around [DartGame]: holds the active game and
/// notifies listeners after every mutation. All actual rules live in
/// [DartGame], which stays framework-free and directly unit-testable.
class GameNotifier extends ChangeNotifier {
  final HistoryStore _history;
  final _repository = UnfinishedGameRepository();
  DartGame? _game;

  /// Id of the saved result while the won game is still on screen.
  String? _savedWin;

  /// Saving runs one step at a time, so an older state can't land last.
  Future<void> _saving = Future.value();
  bool _disposed = false;

  /// Code of the group the result is saved to, or null for this phone only.
  String? _group;

  GameNotifier(this._history) {
    _restore();
  }

  DartGame? get game => _game;

  /// The game to go back to: one that has begun but that nobody has won.
  DartGame? get unfinished => switch (_game) {
    final game? when game.hasStarted && !game.isGameOver => game,
    _ => null,
  };

  Future<void> _restore() async {
    try {
      final saved = await _repository.load();
      if (saved == null || _game != null || _disposed) return;
      _game = saved.game;
      _group = saved.group;
      notifyListeners();
    } catch (e) {
      debugPrint('Could not bring back the unfinished game: $e');
    }
  }

  void startGame({
    required GameMode mode,
    required List<String> playerNames,
    bool doubleIn = false,
    String? group,
  }) {
    _group = group;
    _game = DartGame(mode: mode, playerNames: playerNames, doubleIn: doubleIn);
    _savedWin = null;
    _changed();
  }

  /// Starts the same game again with the same players. The throwing order
  /// moves along by one, so the first throw is shared out over a session.
  void rematch() {
    final last = _game!;
    final names = [for (final p in last.players) p.name];
    startGame(
      mode: last.mode,
      playerNames: [...names.skip(1), names.first],
      doubleIn: last.doubleIn,
      group: _group,
    );
  }

  TurnResult applyTurnScore(int scored) => _finish(_game!.applyTurnScore(scored));

  TurnResult bustTurn() => _finish(_game!.bustTurn());

  TurnResult confirmCheckout(bool finishedOnDouble) =>
      _finish(_game!.confirmCheckout(finishedOnDouble));

  TurnResult confirmDoubleIn(bool hitDouble) => _finish(_game!.confirmDoubleIn(hitDouble));

  /// A won leg goes to the history the moment it's won.
  TurnResult _finish(TurnResult result) {
    if (result.isCheckout) {
      final record = GameRecord.fromGame(_game!);
      final group = _group;
      _savedWin = record.id;
      _save(() => _history.add(record, group: group));
    }
    _changed();
    return result;
  }

  void skipToPlayer(int index) {
    _game!.skipToPlayer(index);
    _changed();
  }

  /// Undoing the winning turn also takes the result out of the history.
  void undoLastTurn() {
    _game!.undoLastTurn();
    _changed();
    final win = _savedWin;
    if (win == null) return;
    _savedWin = null;
    final group = _group;
    // Saved on this phone only if it had left the group: see HistoryStore.add.
    _save(() => _history.delete(win, group: _history.group(group)?.code));
  }

  void endGame() {
    _game = null;
    _savedWin = null;
    _changed();
  }

  void _changed() {
    notifyListeners();
    final game = _game;
    if (game != null && (game.awaitingCheckoutConfirmation || game.awaitingDoubleInConfirmation)) {
      return;
    }
    final playing = unfinished;
    final encoded = playing == null
        ? null
        : UnfinishedGameRepository.encode((game: playing, group: _group));
    _save(() => _repository.save(encoded));
  }

  /// Nothing on screen waits for this.
  void _save(Future<void> Function() write) {
    _saving = _saving.then((_) => write()).catchError((Object e) {
      debugPrint('Could not save the game: $e');
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
