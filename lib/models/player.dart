class Player {
  final String name;
  int score;

  /// Under double-in, a player must hit a double before their scores
  /// count. Always true when double-in isn't in play.
  bool hasOpened;
  final List<int> turnHistory = [];

  /// How many turns this player has busted, kept alongside [turnHistory]
  /// (which only records non-bust totals) so stats can compute a true
  /// per-turn average that counts every turn actually thrown.
  int bustCount = 0;

  Player({required this.name, required this.score, this.hasOpened = true});
}
