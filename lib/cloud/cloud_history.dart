import '../models/game_record.dart';

/// A game as stored in the family history.
class CloudGame {
  final GameRecord record;
  final bool deleted;

  const CloudGame(this.record, {this.deleted = false});
}

/// The family's games as last seen. [online] is false while the phone can't
/// reach the server, in which case [games] may be incomplete.
class CloudSnapshot {
  final List<CloudGame> games;
  final bool online;

  const CloudSnapshot(this.games, {required this.online});
}

/// The shared family history. Kept as an interface so the sync logic can be
/// tested without a real database.
abstract class CloudHistory {
  /// Throws if the server can't be reached.
  Future<bool> familyExists(String code);

  Future<void> createFamily(String code);

  /// Emits whenever any family phone changes the history, and whenever this
  /// phone goes on or offline.
  Stream<CloudSnapshot> watch(String code);

  /// Completes once the server has confirmed the save. Saving the same game
  /// again is harmless.
  Future<void> save(String code, CloudGame game);
}
