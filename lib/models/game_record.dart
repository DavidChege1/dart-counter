import '../models/game.dart';

/// One player's line in a finished [GameRecord].
class PlayerResult {
  final String name;

  /// Non-bust turn totals, in order — see [Player.turnHistory].
  final List<int> turns;
  final int bustCount;
  final int finalScore;
  final bool isWinner;

  const PlayerResult({
    required this.name,
    required this.turns,
    required this.bustCount,
    required this.finalScore,
    required this.isWinner,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'turns': turns,
    'bustCount': bustCount,
    'finalScore': finalScore,
    'isWinner': isWinner,
  };

  factory PlayerResult.fromJson(Map<String, dynamic> json) => PlayerResult(
    name: json['name'] as String,
    turns: (json['turns'] as List).cast<int>(),
    bustCount: json['bustCount'] as int,
    finalScore: json['finalScore'] as int,
    isWinner: json['isWinner'] as bool,
  );
}

/// A persisted record of one completed leg, built from a [DartGame] the
/// moment it's won (see [GameNotifier]'s checkout handling).
class GameRecord {
  final DateTime playedAt;
  final GameMode mode;
  final bool doubleIn;
  final List<PlayerResult> players;

  const GameRecord({
    required this.playedAt,
    required this.mode,
    required this.doubleIn,
    required this.players,
  });

  factory GameRecord.fromGame(DartGame game) {
    return GameRecord(
      playedAt: DateTime.now(),
      mode: game.mode,
      doubleIn: game.doubleIn,
      players: [
        for (final p in game.players)
          PlayerResult(
            name: p.name,
            turns: List<int>.from(p.turnHistory),
            bustCount: p.bustCount,
            finalScore: p.score,
            isWinner: p.score == 0,
          ),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'playedAt': playedAt.toIso8601String(),
    'mode': mode.name,
    'doubleIn': doubleIn,
    'players': players.map((p) => p.toJson()).toList(),
  };

  factory GameRecord.fromJson(Map<String, dynamic> json) => GameRecord(
    playedAt: DateTime.parse(json['playedAt'] as String),
    mode: GameMode.values.byName(json['mode'] as String),
    doubleIn: json['doubleIn'] as bool,
    players: (json['players'] as List)
        .map((p) => PlayerResult.fromJson((p as Map).cast<String, dynamic>()))
        .toList(),
  );
}
