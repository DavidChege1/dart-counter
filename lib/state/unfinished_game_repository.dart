import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/game.dart';

/// A game that nobody has won yet, and the code of the group its result goes
/// to, or null for this phone only.
typedef UnfinishedGame = ({DartGame game, String? group});

/// Keeps the game being played on this phone, so closing the app doesn't lose
/// it.
class UnfinishedGameRepository {
  static const _key = 'unfinished_game';

  static String encode(UnfinishedGame unfinished) =>
      jsonEncode({'game': unfinished.game.toJson(), 'group': unfinished.group});

  Future<UnfinishedGame?> load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    if (saved == null) return null;
    final json = jsonDecode(saved) as Map<String, dynamic>;
    return (
      game: DartGame.fromJson(json['game'] as Map<String, dynamic>),
      group: json['group'] as String?,
    );
  }

  /// Takes a game from [encode], or null when there is nothing to keep.
  Future<void> save(String? encoded) async {
    final prefs = await SharedPreferences.getInstance();
    encoded == null ? await prefs.remove(_key) : await prefs.setString(_key, encoded);
  }
}
