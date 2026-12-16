import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/game.dart';
import '../models/game_record.dart';
import 'history_store.dart';

/// Thin Flutter-aware wrapper around [DartGame]: holds the active game and
/// notifies listeners after every mutation. All actual rules live in
/// [DartGame], which stays framework-free and directly unit-testable.
class GameNotifier extends ChangeNotifier {
  final HistoryStore _history;
  DartGame? _game;

  /// Code of the group the result is saved to, or null for this phone only.
  String? _group;

  GameNotifier(this._history);

  DartGame? get game => _game;

  void startGame({
    required GameMode mode,
    required List<String> playerNames,
    bool doubleIn = false,
    String? group,
  }) {
    _group = group;
    _game = DartGame(mode: mode, playerNames: playerNames, doubleIn: doubleIn);
    notifyListeners();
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

  TurnResult applyTurnScore(int scored) {
    final result = _game!.applyTurnScore(scored);
    _maybePersist(result);
    notifyListeners();
    return result;
  }

  TurnResult bustTurn() {
    final result = _game!.bustTurn();
    notifyListeners();
    return result;
  }

  TurnResult confirmCheckout(bool finishedOnDouble) {
    final result = _game!.confirmCheckout(finishedOnDouble);
    _maybePersist(result);
    notifyListeners();
    return result;
  }

  TurnResult confirmDoubleIn(bool hitDouble) {
    final result = _game!.confirmDoubleIn(hitDouble);
    _maybePersist(result);
    notifyListeners();
    return result;
  }

  /// Saves the finished leg to history the moment it's won. Fire-and-forget:
  /// nothing in the UI needs to wait on the write or on the group sync.
  void _maybePersist(TurnResult result) {
    if (result.isCheckout) {
      unawaited(_history.add(GameRecord.fromGame(_game!), group: _group));
    }
  }

  void skipToPlayer(int index) {
    _game!.skipToPlayer(index);
    notifyListeners();
  }

  void undoLastTurn() {
    _game!.undoLastTurn();
    notifyListeners();
  }

  void endGame() {
    _game = null;
    notifyListeners();
  }
}
