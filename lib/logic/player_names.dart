import '../models/game_record.dart';

/// Player names come from free typing on several phones, so "Dad", "dad " and
/// "DAD" must all count as one person. Two names are the same player when
/// their keys match.
String playerKey(String name) => tidyName(name).toLowerCase();

String tidyName(String name) => name.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Stand-ins used when no name was entered, not real people.
final _placeholder = RegExp(r'^player( \d+)?$');

/// Everyone who has played, most frequent first, spelled as in their latest
/// game. Expects [games] oldest first.
List<String> knownPlayers(List<GameRecord> games) {
  final spelling = <String, String>{};
  final played = <String, int>{};
  for (final game in games) {
    for (final player in game.players) {
      final key = playerKey(player.name);
      if (key.isEmpty || _placeholder.hasMatch(key)) continue;
      spelling[key] = tidyName(player.name);
      played[key] = (played[key] ?? 0) + 1;
    }
  }
  final keys = spelling.keys.toList()
    ..sort((a, b) {
      final byGames = played[b]!.compareTo(played[a]!);
      return byGames != 0 ? byGames : a.compareTo(b);
    });
  return [for (final key in keys) spelling[key]!];
}
