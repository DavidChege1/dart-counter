import 'package:flutter/foundation.dart';

import '../models/game.dart';

/// Thin Flutter-aware wrapper around [DartGame]: holds the active game and
/// notifies listeners after every mutation. All actual rules live in
/// [DartGame], which stays framework-free and directly unit-testable.
class GameNotifier extends ChangeNotifier {
  DartGame? _game;

  DartGame? get game => _game;

  void startGame({
    required GameMode mode,
    required List<String> playerNames,
    bool doubleIn = false,
  }) {
    _game = DartGame(mode: mode, playerNames: playerNames, doubleIn: doubleIn);
    notifyListeners();
  }

  TurnResult applyTurnScore(int scored) {
    final result = _game!.applyTurnScore(scored);
    notifyListeners();
    return result;
  }

  TurnResult confirmCheckout(bool finishedOnDouble) {
    final result = _game!.confirmCheckout(finishedOnDouble);
    notifyListeners();
    return result;
  }

  TurnResult confirmDoubleIn(bool hitDouble) {
    final result = _game!.confirmDoubleIn(hitDouble);
    notifyListeners();
    return result;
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
