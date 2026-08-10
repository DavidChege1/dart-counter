class Player {
  final String name;
  int score;

  /// Under double-in, a player must hit a double before their scores
  /// count. Always true when double-in isn't in play.
  bool hasOpened;
  final List<int> turnHistory = [];

  Player({required this.name, required this.score, this.hasOpened = true});
}
