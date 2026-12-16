import 'package:dart_counter/models/game.dart';
import 'package:flutter_test/flutter_test.dart';

/// Drives Alice's score down to [remaining] via full turns (with filler
/// misses from Bob in between) without triggering a checkout, leaving it
/// as Alice's turn again once she reaches that score.
DartGame driveAliceTo(int remaining) {
  final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob']);
  var toGo = 501 - remaining;
  while (toGo > 0) {
    final chunk = toGo > 180 ? 180 : toGo;
    game.applyTurnScore(chunk);
    toGo -= chunk;
    game.applyTurnScore(0); // Bob's filler turn, hands the turn back to Alice
  }
  return game;
}

void main() {
  group('DartGame setup', () {
    test('501 mode starts each player at 501', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob']);
      expect(game.players.map((p) => p.score), [501, 501]);
    });

    test('301 mode starts each player at 301', () {
      final game = DartGame(mode: GameMode.x301, playerNames: ['Alice', 'Bob']);
      expect(game.players.map((p) => p.score), [301, 301]);
    });

    test('requires at least 2 players', () {
      expect(
        () => DartGame(mode: GameMode.x501, playerNames: ['Alice']),
        throwsArgumentError,
      );
    });
  });

  group('applyTurnScore', () {
    test('subtracts score and advances to next player', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob']);
      final result = game.applyTurnScore(60);

      expect(result.isBust, isFalse);
      expect(result.scoreAfter, 441);
      expect(game.players[0].score, 441);
      expect(game.currentPlayerIndex, 1);
    });

    test('going below zero is a bust and does not change score', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob']);
      game.applyTurnScore(180); // Alice 321
      game.applyTurnScore(0); // Bob misses
      game.applyTurnScore(180); // Alice 141
      game.applyTurnScore(0); // Bob misses
      final bustResult = game.applyTurnScore(160); // Alice: 141 - 160 < 0

      expect(bustResult.isBust, isTrue);
      expect(game.players[0].score, 141, reason: 'bust must not change score');
      expect(game.currentPlayerIndex, 1, reason: 'turn still passes after a bust');
      expect(game.players[0].bustCount, 1);
    });

    test('remaining exactly 1 under double-out is always a bust', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob']);
      game.applyTurnScore(180); // Alice 321
      game.applyTurnScore(0);
      game.applyTurnScore(180); // Alice 141
      game.applyTurnScore(0);
      final result = game.applyTurnScore(140); // Alice: 141 - 140 = 1

      expect(result.isBust, isTrue);
      expect(game.players[0].score, 141);
      expect(game.players[0].bustCount, 1);
    });
  });

  group('checkout confirmation flow', () {
    test('confirming a double finishes the game with a winner', () {
      final game = driveAliceTo(40);
      final pending = game.applyTurnScore(40);

      expect(pending.needsDoubleConfirmation, isTrue);
      expect(game.awaitingCheckoutConfirmation, isTrue);
      expect(game.players[0].score, 40, reason: 'score unchanged until confirmed');

      final result = game.confirmCheckout(true);

      expect(result.isCheckout, isTrue);
      expect(result.isBust, isFalse);
      expect(game.players[0].score, 0);
      expect(game.isGameOver, isTrue);
      expect(game.winner.name, 'Alice');
    });

    test('denying the double-out confirmation is a bust', () {
      final game = driveAliceTo(40);
      game.applyTurnScore(40);
      final result = game.confirmCheckout(false);

      expect(result.isBust, isTrue);
      expect(game.players[0].score, 40, reason: 'bust reverts to pre-turn score');
      expect(game.isGameOver, isFalse);
      expect(game.awaitingCheckoutConfirmation, isFalse);
    });
  });

  group('undoLastTurn', () {
    test('restores score and current player after a normal turn', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob']);
      game.applyTurnScore(60);
      game.undoLastTurn();

      expect(game.players[0].score, 501);
      expect(game.currentPlayerIndex, 0);
      expect(game.players[0].turnHistory, isEmpty);
    });

    test('restores state after undoing a bust', () {
      final game = driveAliceTo(41);
      final bustResult = game.applyTurnScore(60); // Alice: 41 - 60 < 0
      expect(bustResult.isBust, isTrue);
      expect(game.players[0].score, 41);
      expect(game.players[0].bustCount, 1);

      game.undoLastTurn();

      expect(game.currentPlayerIndex, 0);
      expect(game.players[0].score, 41);
      expect(game.players[0].bustCount, 0, reason: 'undo must revert the bust count too');
    });
  });

  group('double-in', () {
    test('players start unopened when double-in is enabled', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob'], doubleIn: true);
      expect(game.players.every((p) => !p.hasOpened), isTrue);
    });

    test('players start opened when double-in is disabled (default)', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob']);
      expect(game.players.every((p) => p.hasOpened), isTrue);
    });

    test('scoring while unopened is held pending and does not change score', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob'], doubleIn: true);
      final result = game.applyTurnScore(60);

      expect(result.needsDoubleInConfirmation, isTrue);
      expect(game.awaitingDoubleInConfirmation, isTrue);
      expect(game.players[0].score, 501, reason: 'score unchanged until confirmed');
      expect(game.players[0].hasOpened, isFalse);
    });

    test('confirming no double means the whole turn is void', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob'], doubleIn: true);
      game.applyTurnScore(60);
      final result = game.confirmDoubleIn(false);

      expect(result.isBust, isFalse);
      expect(result.scoreAfter, 501);
      expect(game.players[0].score, 501);
      expect(game.players[0].hasOpened, isFalse);
      expect(game.currentPlayerIndex, 1, reason: 'turn still passes to Bob');
      expect(game.awaitingDoubleInConfirmation, isFalse);
    });

    test('confirming a double opens the player and counts the whole turn', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob'], doubleIn: true);
      game.applyTurnScore(60);
      final result = game.confirmDoubleIn(true);

      expect(result.isBust, isFalse);
      expect(result.scoreAfter, 441);
      expect(game.players[0].score, 441);
      expect(game.players[0].hasOpened, isTrue);
      expect(game.currentPlayerIndex, 1);
    });

    test('once opened, later turns skip the double-in confirmation', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob'], doubleIn: true);
      game.applyTurnScore(60);
      game.confirmDoubleIn(true); // Alice opens at 441, Bob's turn
      game.applyTurnScore(0); // Bob's unopened turn is separate from Alice's

      // Bob still needs to open; Alice (already opened) goes next normally.
      game.confirmDoubleIn(false);
      final aliceResult = game.applyTurnScore(60);

      expect(aliceResult.needsDoubleInConfirmation, isFalse);
      expect(aliceResult.scoreAfter, 381);
    });

    test('undoing a declined double-in leaves the player unopened', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob'], doubleIn: true);
      game.applyTurnScore(60);
      game.confirmDoubleIn(false);
      game.undoLastTurn();

      expect(game.currentPlayerIndex, 0);
      expect(game.players[0].hasOpened, isFalse);
      expect(game.players[0].score, 501);
    });

    test('undoing a confirmed double-in reverts to unopened', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob'], doubleIn: true);
      game.applyTurnScore(60);
      game.confirmDoubleIn(true);
      game.undoLastTurn();

      expect(game.currentPlayerIndex, 0);
      expect(game.players[0].hasOpened, isFalse);
      expect(game.players[0].score, 501);
    });

    test('applyTurnScore throws while a double-in confirmation is pending', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob'], doubleIn: true);
      game.applyTurnScore(60);
      expect(() => game.applyTurnScore(20), throwsStateError);
    });

    test('confirmDoubleIn throws when nothing is pending', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob'], doubleIn: true);
      expect(() => game.confirmDoubleIn(true), throwsStateError);
    });
  });

  group('skipToPlayer', () {
    test('records a 0-score turn for each player skipped over', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob', 'Carol']);
      game.skipToPlayer(2);

      expect(game.currentPlayerIndex, 2);
      expect(game.players[0].score, 501, reason: 'skipped players keep their score');
      expect(game.players[1].score, 501);
      expect(game.players[0].turnHistory, [0]);
      expect(game.players[1].turnHistory, [0]);
      expect(game.players[2].turnHistory, isEmpty, reason: 'the target player has not gone yet');
    });

    test('wraps around to reach an earlier player next round', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob', 'Carol']);
      game.skipToPlayer(1); // Alice misses
      game.applyTurnScore(60); // Bob scores, now Carol's turn
      game.skipToPlayer(1); // Carol misses, wraps past Alice to Bob

      expect(game.currentPlayerIndex, 1);
      expect(game.players[2].turnHistory, [0]);
      expect(game.players[0].turnHistory, [0, 0]);
    });

    test('tapping the current player is a no-op', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob']);
      game.skipToPlayer(0);

      expect(game.currentPlayerIndex, 0);
      expect(game.players[0].turnHistory, isEmpty);
    });

    test('does not trigger a double-in confirmation for skipped players', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob', 'Carol'], doubleIn: true);
      game.skipToPlayer(2);

      expect(game.awaitingDoubleInConfirmation, isFalse);
      expect(game.players[0].hasOpened, isFalse);
      expect(game.players[1].hasOpened, isFalse);
      expect(game.currentPlayerIndex, 2);
    });

    test('undoLastTurn reverses one skip at a time', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob', 'Carol']);
      game.skipToPlayer(2);

      game.undoLastTurn();
      expect(game.currentPlayerIndex, 1);

      game.undoLastTurn();
      expect(game.currentPlayerIndex, 0);
    });

    test('throws for an out-of-range index', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob']);
      expect(() => game.skipToPlayer(5), throwsArgumentError);
      expect(() => game.skipToPlayer(-1), throwsArgumentError);
    });

    test('throws while a checkout confirmation is pending', () {
      final game = driveAliceTo(40);
      game.applyTurnScore(40);
      expect(() => game.skipToPlayer(1), throwsStateError);
    });

    test('throws while a double-in confirmation is pending', () {
      final game = DartGame(mode: GameMode.x501, playerNames: ['Alice', 'Bob'], doubleIn: true);
      game.applyTurnScore(60);
      expect(() => game.skipToPlayer(1), throwsStateError);
    });
  });

  group('bustTurn', () {
    test('keeps the score, counts a bust and can be undone', () {
      final game = DartGame(mode: GameMode.x301, playerNames: ['A', 'B']);
      final result = game.bustTurn();

      expect(result.isBust, isTrue);
      expect(game.players[0].score, 301);
      expect(game.players[0].bustCount, 1);
      expect(game.currentPlayerIndex, 1);

      game.undoLastTurn();
      expect(game.players[0].bustCount, 0);
      expect(game.currentPlayerIndex, 0);
    });

    test('is just a turn without score before opening under double-in', () {
      final game = DartGame(mode: GameMode.x301, playerNames: ['A', 'B'], doubleIn: true);
      final result = game.bustTurn();

      expect(result.isBust, isFalse);
      expect(game.players[0].turnHistory, [0]);
      expect(game.players[0].hasOpened, isFalse);
      expect(game.currentPlayerIndex, 1);
    });
  });
}
