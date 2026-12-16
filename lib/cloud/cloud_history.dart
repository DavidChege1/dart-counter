import '../models/dart_group.dart';
import '../models/game_record.dart';

/// A game as stored in a group's history.
class CloudGame {
  final GameRecord record;
  final bool deleted;

  /// Hidden id of the phone that saved it. Null until it has been uploaded.
  final String? savedBy;

  const CloudGame(this.record, {this.deleted = false, this.savedBy});
}

/// A group's games as last seen. [online] is false while the phone can't
/// reach the server, in which case [games] may be incomplete.
class CloudSnapshot {
  final List<CloudGame> games;
  final bool online;

  const CloudSnapshot(this.games, {required this.online});
}

/// The groups' shared histories. Kept as an interface so the sync logic can
/// be tested without a real database.
abstract class CloudHistory {
  /// This phone's hidden id, or null if it has never been online.
  String? get userId;

  /// Null if no group has that code. Throws if the server can't be reached.
  Future<DartGroup?> findGroup(String code);

  /// Creates a group owned by this phone.
  Future<DartGroup> createGroup(String code, String name);

  /// Emits whenever any phone changes the group's history, and whenever this
  /// phone goes on or offline.
  Stream<CloudSnapshot> watch(String code);

  /// Completes once the server has confirmed the save. Saving the same game
  /// again is harmless.
  Future<void> save(String code, CloudGame game);
}
