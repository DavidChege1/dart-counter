import 'player.dart';

enum GameMode { x501, x301 }

extension GameModeDetails on GameMode {
  String get label => '$startingScore';

  int get startingScore => switch (this) {
    GameMode.x501 => 501,
    GameMode.x301 => 301,
  };
}

class TurnResult {
  final bool isBust;
  final bool isCheckout;

  /// True when the turn brought a player to exactly 0 under double-out and
  /// is waiting on [DartGame.confirmCheckout] before the turn is finalized.
  final bool needsDoubleConfirmation;

  /// True when the player hasn't opened yet under double-in and is waiting
  /// on [DartGame.confirmDoubleIn] before the turn is finalized.
  final bool needsDoubleInConfirmation;
  final int scoreBefore;
  final int scoreAfter;

  const TurnResult({
    this.isBust = false,
    this.isCheckout = false,
    this.needsDoubleConfirmation = false,
    this.needsDoubleInConfirmation = false,
    required this.scoreBefore,
    required this.scoreAfter,
  });
}

class _TurnRecord {
  final int playerIndex;
  final int scoreBefore;
  final bool wasBust;

  /// Whether the player had already opened (under double-in) before this
  /// turn, so [DartGame.undoLastTurn] can restore it exactly.
  final bool hadOpenedBefore;

  const _TurnRecord({
    required this.playerIndex,
    required this.scoreBefore,
    required this.wasBust,
    required this.hadOpenedBefore,
  });

  Map<String, dynamic> toJson() => {
    'player': playerIndex,
    'scoreBefore': scoreBefore,
    'bust': wasBust,
    'openedBefore': hadOpenedBefore,
  };

  factory _TurnRecord.fromJson(Map<String, dynamic> json) => _TurnRecord(
    playerIndex: json['player'] as int,
    scoreBefore: json['scoreBefore'] as int,
    wasBust: json['bust'] as bool,
    hadOpenedBefore: json['openedBefore'] as bool,
  );
}

/// Pure game-rules model for a single leg of darts. Has no Flutter
/// dependency so it can be unit tested directly.
class DartGame {
  final GameMode mode;
  final List<Player> players;
  final bool doubleOut;

  /// Under double-in, a player's score doesn't count until they hit a
  /// double at some point in a turn (see [confirmDoubleIn]).
  final bool doubleIn;

  int currentPlayerIndex = 0;
  int? _pendingScore;
  bool _pendingHadOpenedBefore = true;
  int? _pendingOpenScore;
  final List<_TurnRecord> _history = [];

  DartGame({
    required this.mode,
    required List<String> playerNames,
    this.doubleOut = true,
    this.doubleIn = false,
  }) : players = [
         for (final name in playerNames)
           Player(name: name, score: mode.startingScore, hasOpened: !doubleIn),
       ] {
    if (players.length < 2) {
      throw ArgumentError('A game needs at least 2 players');
    }
  }

  /// Everything needed to carry on later. A turn still waiting for a
  /// confirmation isn't part of it, so don't save in the middle of one.
  Map<String, dynamic> toJson() => {
    'mode': mode.name,
    'doubleOut': doubleOut,
    'doubleIn': doubleIn,
    'currentPlayer': currentPlayerIndex,
    'players': [
      for (final p in players)
        {
          'name': p.name,
          'score': p.score,
          'hasOpened': p.hasOpened,
          'turns': p.turnHistory,
          'bustCount': p.bustCount,
        },
    ],
    'history': [for (final turn in _history) turn.toJson()],
  };

  factory DartGame.fromJson(Map<String, dynamic> json) {
    final saved = (json['players'] as List).cast<Map<String, dynamic>>();
    final game = DartGame(
      mode: GameMode.values.byName(json['mode'] as String),
      playerNames: [for (final p in saved) p['name'] as String],
      doubleOut: json['doubleOut'] as bool,
      doubleIn: json['doubleIn'] as bool,
    );
    game.currentPlayerIndex = json['currentPlayer'] as int;
    for (final (i, p) in saved.indexed) {
      game.players[i]
        ..score = p['score'] as int
        ..hasOpened = p['hasOpened'] as bool
        ..bustCount = p['bustCount'] as int
        ..turnHistory.addAll((p['turns'] as List).cast<int>());
    }
    game._history.addAll([
      for (final turn in json['history'] as List)
        _TurnRecord.fromJson(turn as Map<String, dynamic>),
    ]);
    return game;
  }

  /// True once there is a turn to lose, or to undo.
  bool get hasStarted => _history.isNotEmpty;

  Player get currentPlayer => players[currentPlayerIndex];

  /// True while a turn that reached exactly 0 is waiting for the player to
  /// confirm they finished on a double (see [confirmCheckout]).
  bool get awaitingCheckoutConfirmation => _pendingScore != null;

  /// True while a turn is waiting for the player to confirm they hit a
  /// double to open (see [confirmDoubleIn]).
  bool get awaitingDoubleInConfirmation => _pendingOpenScore != null;

  bool get isGameOver => players.any((p) => p.score == 0);

  Player get winner => players.firstWhere((p) => p.score == 0);

  /// Applies the total score thrown this turn. Under double-in, if the
  /// current player hasn't opened yet the turn is held pending until
  /// [confirmDoubleIn] is called. Otherwise, if the turn brings the player
  /// to exactly 0 under double-out, it's held pending on [confirmCheckout].
  TurnResult applyTurnScore(int scored) {
    if (scored < 0 || scored > 180) {
      throw ArgumentError('Invalid turn score: $scored');
    }
    if (_pendingScore != null || _pendingOpenScore != null) {
      throw StateError('Resolve the pending confirmation first');
    }

    if (doubleIn && !currentPlayer.hasOpened) {
      _pendingOpenScore = scored;
      return TurnResult(
        needsDoubleInConfirmation: true,
        scoreBefore: currentPlayer.score,
        scoreAfter: currentPlayer.score,
      );
    }

    return _applyOpenedTurn(scored, hadOpenedBefore: currentPlayer.hasOpened);
  }

  /// Resolves a turn left pending by [applyTurnScore] under double-in. A
  /// "no" answer means none of this turn's points count (the whole turn is
  /// void, not just a partial bust), but a "yes" answer opens the player
  /// and counts the entire turn's score normally, including any bust or
  /// checkout it would otherwise trigger.
  TurnResult confirmDoubleIn(bool hitDouble) {
    final scored = _pendingOpenScore;
    if (scored == null) {
      throw StateError('No double-in confirmation pending');
    }
    _pendingOpenScore = null;

    if (!hitDouble) {
      final score = currentPlayer.score;
      return _finishTurn(
        bust: false,
        scored: 0,
        scoreBefore: score,
        scoreAfter: score,
        hadOpenedBefore: false,
      );
    }

    currentPlayer.hasOpened = true;
    return _applyOpenedTurn(scored, hadOpenedBefore: false);
  }

  TurnResult _applyOpenedTurn(int scored, {required bool hadOpenedBefore}) {
    final scoreBefore = currentPlayer.score;
    final remaining = scoreBefore - scored;

    if (remaining < 0 || (doubleOut && remaining == 1)) {
      return _finishTurn(
        bust: true,
        scored: scored,
        scoreBefore: scoreBefore,
        scoreAfter: scoreBefore,
        hadOpenedBefore: hadOpenedBefore,
      );
    }

    if (remaining == 0 && doubleOut) {
      _pendingScore = scored;
      _pendingHadOpenedBefore = hadOpenedBefore;
      return TurnResult(
        needsDoubleConfirmation: true,
        scoreBefore: scoreBefore,
        scoreAfter: scoreBefore,
      );
    }

    return _finishTurn(
      bust: false,
      scored: scored,
      scoreBefore: scoreBefore,
      scoreAfter: remaining,
      hadOpenedBefore: hadOpenedBefore,
    );
  }

  /// Resolves a turn left pending by [applyTurnScore]. A "no" answer means
  /// the player didn't finish on a double, which is a bust.
  TurnResult confirmCheckout(bool finishedOnDouble) {
    final scored = _pendingScore;
    if (scored == null) {
      throw StateError('No checkout confirmation pending');
    }
    _pendingScore = null;
    final hadOpenedBefore = _pendingHadOpenedBefore;
    final scoreBefore = currentPlayer.score;

    if (!finishedOnDouble) {
      return _finishTurn(
        bust: true,
        scored: scored,
        scoreBefore: scoreBefore,
        scoreAfter: scoreBefore,
        hadOpenedBefore: hadOpenedBefore,
      );
    }

    return _finishTurn(
      bust: false,
      scored: scored,
      scoreBefore: scoreBefore,
      scoreAfter: 0,
      hadOpenedBefore: hadOpenedBefore,
    );
  }

  /// Ends the current turn as a bust without needing the score. A player who
  /// hasn't opened yet under double-in has nothing to bust, so for them it's
  /// just a turn with no score.
  TurnResult bustTurn() {
    if (_pendingScore != null || _pendingOpenScore != null) {
      throw StateError('Resolve the pending confirmation first');
    }
    final score = currentPlayer.score;
    return _finishTurn(
      bust: currentPlayer.hasOpened,
      scored: 0,
      scoreBefore: score,
      scoreAfter: score,
      hadOpenedBefore: currentPlayer.hasOpened,
    );
  }

  /// Jumps straight to [targetIndex], silently recording a 0-score turn for
  /// every player skipped over — for when they missed and nobody bothered
  /// entering it. Bypasses the double-in confirmation flow entirely, since a
  /// missed turn never opens a player and shouldn't need a "hit a double?"
  /// prompt just to skip past someone.
  void skipToPlayer(int targetIndex) {
    if (targetIndex < 0 || targetIndex >= players.length) {
      throw ArgumentError('Invalid player index: $targetIndex');
    }
    if (_pendingScore != null || _pendingOpenScore != null) {
      throw StateError('Resolve the pending confirmation first');
    }
    while (currentPlayerIndex != targetIndex) {
      final score = currentPlayer.score;
      _finishTurn(
        bust: false,
        scored: 0,
        scoreBefore: score,
        scoreAfter: score,
        hadOpenedBefore: currentPlayer.hasOpened,
      );
    }
  }

  /// Reverts the most recent completed turn (bust or not) and returns
  /// control to the player who took it. No-op if there is no history.
  void undoLastTurn() {
    if (_history.isEmpty) return;
    final record = _history.removeLast();
    currentPlayerIndex = record.playerIndex;
    players[record.playerIndex].hasOpened = record.hadOpenedBefore;
    if (!record.wasBust) {
      players[record.playerIndex].score = record.scoreBefore;
      players[record.playerIndex].turnHistory.removeLast();
    } else {
      players[record.playerIndex].bustCount--;
    }
  }

  TurnResult _finishTurn({
    required bool bust,
    required int scored,
    required int scoreBefore,
    required int scoreAfter,
    required bool hadOpenedBefore,
  }) {
    final playerIndex = currentPlayerIndex;
    _history.add(
      _TurnRecord(
        playerIndex: playerIndex,
        scoreBefore: scoreBefore,
        wasBust: bust,
        hadOpenedBefore: hadOpenedBefore,
      ),
    );

    if (!bust) {
      players[playerIndex].score = scoreAfter;
      players[playerIndex].turnHistory.add(scored);
    } else {
      players[playerIndex].bustCount++;
    }

    final isCheckout = !bust && scoreAfter == 0;
    if (!isCheckout) {
      currentPlayerIndex = (currentPlayerIndex + 1) % players.length;
    }

    return TurnResult(
      isBust: bust,
      isCheckout: isCheckout,
      scoreBefore: scoreBefore,
      scoreAfter: bust ? scoreBefore : scoreAfter,
    );
  }
}
