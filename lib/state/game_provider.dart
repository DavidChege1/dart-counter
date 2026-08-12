import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/game.dart';
import '../models/game_record.dart';
import 'history_repository.dart';

/// Thin Flutter-aware wrapper around [DartGame]: holds the active game and
/// notifies listeners after every mutation. All actual rules live in
/// [DartGame], which stays framework-free and directly unit-testable.
class GameNotifier extends ChangeNotifier {
  final HistoryRepository _historyRepo;
  DartGame? _game;

  GameNotifier({HistoryRepository? historyRepository})
    : _historyRepo = historyRepository ?? HistoryRepository();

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
    _maybePersist(result);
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
  /// it's a local write nothing in the UI needs to wait on.
  void _maybePersist(TurnResult result) {
    if (result.isCheckout) {
      unawaited(_historyRepo.add(GameRecord.fromGame(_game!)));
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
