import 'dart:math';

import 'game.dart';
import 'player.dart';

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

  factory PlayerResult.fromPlayer(Player player) => PlayerResult(
    name: player.name,
    turns: List<int>.from(player.turnHistory),
    bustCount: player.bustCount,
    finalScore: player.score,
    isWinner: player.score == 0,
  );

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
  /// Identifies this game on every phone, so syncing the same game twice
  /// can never create a duplicate.
  final String id;
  final DateTime playedAt;
  final GameMode mode;
  final bool doubleIn;
  final List<PlayerResult> players;

  GameRecord({
    String? id,
    required this.playedAt,
    required this.mode,
    required this.doubleIn,
    required this.players,
  }) : id = id ?? _newId();

  static final _random = Random.secure();

  static String _newId() => [
    for (var i = 0; i < 16; i++) _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  PlayerResult get winner =>
      players.firstWhere((p) => p.isWinner, orElse: () => players.first);

  factory GameRecord.fromGame(DartGame game) {
    return GameRecord(
      playedAt: DateTime.now(),
      mode: game.mode,
      doubleIn: game.doubleIn,
      players: game.players.map(PlayerResult.fromPlayer).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    // UTC, so phones in different time zones agree on when it was played.
    'playedAt': playedAt.toUtc().toIso8601String(),
    'mode': mode.name,
    'doubleIn': doubleIn,
    'players': players.map((p) => p.toJson()).toList(),
  };

  factory GameRecord.fromJson(Map<String, dynamic> json) {
    final playedAt = DateTime.parse(json['playedAt'] as String).toLocal();
    return GameRecord(
      // Games saved before v1.2.0 have no id; derive one from the time they
      // were played so it comes out the same on every load.
      id: json['id'] as String? ?? 'legacy-${playedAt.microsecondsSinceEpoch}',
      playedAt: playedAt,
      mode: GameMode.values.byName(json['mode'] as String),
      doubleIn: json['doubleIn'] as bool,
      players: (json['players'] as List)
          .map((p) => PlayerResult.fromJson((p as Map).cast<String, dynamic>()))
          .toList(),
    );
  }
}
