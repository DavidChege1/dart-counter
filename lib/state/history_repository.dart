import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../cloud/cloud_history.dart';
import '../models/dart_group.dart';
import '../models/game_record.dart';

/// A game saved on this phone, with what the app needs to know about it.
class StoredGame {
  final GameRecord record;

  /// Code of the group it belongs to, or null if it's only on this phone.
  final String? group;
  final bool deleted;

  /// Whether the group's history has this exact state.
  final bool synced;

  /// Hidden id of the phone that saved it. Null until it has been uploaded,
  /// which means it was this one.
  final String? savedBy;

  const StoredGame(
    this.record, {
    this.group,
    this.deleted = false,
    this.synced = false,
    this.savedBy,
  });
}

/// This phone's own copy of every game: one JSON string per game under a
/// single SharedPreferences key. It is the source of truth for the UI, so
/// everything works offline; the cloud only ever adds to it.
///
/// Each stored game carries local fields next to its data: `group`, `synced`,
/// `deleted` and `savedBy` (see [StoredGame]). A group's deleted games are
/// hidden rather than removed, otherwise the next sync would bring them back.
class HistoryRepository {
  static const _gamesKey = 'game_history';
  static const _groupsKey = 'groups';
  static const _selectedKey = 'selected_group';

  /// Every change is read-modify-write on one key, so they run one at a time.
  /// Without this, finishing a game mid-sync could lose it.
  Future<void> _queue = Future.value();

  /// Oldest first, including deleted ones.
  Future<List<StoredGame>> loadAll() async {
    final games = <StoredGame>[];
    for (final entry in await _read()) {
      final record = _tryParse(entry);
      if (record == null) continue;
      games.add(
        StoredGame(
          record,
          group: entry['group'] as String?,
          deleted: entry['deleted'] == true,
          synced: entry['synced'] == true,
          savedBy: entry['savedBy'] as String?,
        ),
      );
    }
    return games..sort((a, b) => a.record.playedAt.compareTo(b.record.playedAt));
  }

  Future<void> add(GameRecord record, {String? group}) =>
      _update((entries) => entries.add({...record.toJson(), 'group': group}));

  Future<void> delete(String id, {String? group}) =>
      _update((entries) => _deleteEntry(entries, id, group));

  /// Moves games between groups, or on and off "this phone only" (null).
  Future<void> move(Iterable<String> ids, {String? from, String? to}) => _update((entries) {
    for (final id in ids.toList()) {
      final game = _find(entries, id, from);
      if (game == null || game['deleted'] == true) continue;
      final moved = {...game, 'group': to, 'synced': false}..remove('savedBy');
      // A group that deleted this game before would only delete it again.
      if (_find(entries, id, to) != null) moved['id'] = GameRecord.newId();
      _deleteEntry(entries, id, from);
      entries.add(moved);
    }
  });

  /// Records that the group's history now holds [game] in this state. Ignored
  /// if the game was deleted here while the upload was still under way.
  Future<void> markSynced(CloudGame game, String group, String? savedBy) => _update((entries) {
    final entry = _find(entries, game.record.id, group);
    if (entry == null || (entry['deleted'] == true) != game.deleted) return;
    entry['synced'] = true;
    entry['savedBy'] ??= savedBy;
  });

  /// Adds games from a group's history. A delete on either side wins, and
  /// games the group doesn't have are always kept.
  Future<void> mergeCloud(String group, List<CloudGame> cloudGames) => _update((entries) {
    final inGroup = <String?, Map<String, dynamic>>{};
    final onPhone = <String?, Map<String, dynamic>>{};
    for (final entry in entries) {
      if (entry['group'] == group) inGroup[_idOf(entry)] = entry;
      if (entry['group'] == null) onPhone[_idOf(entry)] = entry;
    }
    for (final game in cloudGames) {
      var local = inGroup[game.record.id];
      // Kept from an earlier stay in this group, so it isn't a second game.
      if (local == null && !game.deleted) {
        local = onPhone[game.record.id];
        local?['group'] = group;
      }
      if (local == null) {
        entries.add({
          ...game.record.toJson(),
          'group': group,
          'deleted': game.deleted,
          'synced': true,
          'savedBy': game.savedBy,
        });
      } else {
        final deletedHere = local['deleted'] == true;
        local['deleted'] = deletedHere || game.deleted;
        local['synced'] = !deletedHere || game.deleted;
        local['savedBy'] = game.savedBy;
      }
    }
  });

  /// Forgets a group's games, but keeps the ones this phone saved, so leaving
  /// a group can't lose them.
  Future<void> detachGroup(String group, String? userId) => _update((entries) {
    final kept = {
      for (final entry in entries)
        if (entry['group'] == null) _idOf(entry),
    };
    entries.removeWhere((entry) {
      if (entry['group'] != group) return false;
      final savedBy = entry['savedBy'];
      // Without an id there's no telling whose they are, so keep them all.
      final mine = userId == null || savedBy == null || savedBy == userId;
      return !mine || entry['deleted'] == true || kept.contains(_idOf(entry));
    });
    for (final entry in entries.where((e) => e['group'] == group)) {
      entry
        ..['group'] = null
        ..['synced'] = false
        ..remove('savedBy');
    }
  });

  Future<List<DartGroup>> loadGroups() async => [
    for (final raw in (await SharedPreferences.getInstance()).getStringList(_groupsKey) ?? const <String>[])
      DartGroup.fromJson(jsonDecode(raw) as Map<String, dynamic>),
  ];

  Future<void> saveGroups(List<DartGroup> groups) async =>
      (await SharedPreferences.getInstance()).setStringList(_groupsKey, [
        for (final group in groups) jsonEncode(group.toJson()),
      ]);

  /// The group new games go to, or null for this phone only.
  Future<String?> loadSelected() async =>
      (await SharedPreferences.getInstance()).getString(_selectedKey);

  Future<void> saveSelected(String? code) async {
    final prefs = await SharedPreferences.getInstance();
    code == null ? await prefs.remove(_selectedKey) : await prefs.setString(_selectedKey, code);
  }

  Future<List<Map<String, dynamic>>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    return [
      for (final raw in prefs.getStringList(_gamesKey) ?? const <String>[])
        jsonDecode(raw) as Map<String, dynamic>,
    ];
  }

  Future<void> _update(void Function(List<Map<String, dynamic>> entries) change) {
    final result = _queue.then((_) async {
      final entries = await _read();
      change(entries);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_gamesKey, [for (final entry in entries) jsonEncode(entry)]);
    });
    _queue = result.catchError((_) {});
    return result;
  }

  static Map<String, dynamic>? _find(
    List<Map<String, dynamic>> entries,
    String id,
    String? group,
  ) {
    for (final entry in entries) {
      if (entry['group'] == group && _idOf(entry) == id) return entry;
    }
    return null;
  }

  static void _deleteEntry(List<Map<String, dynamic>> entries, String id, String? group) {
    final entry = _find(entries, id, group);
    if (entry == null) return;
    if (group == null) {
      entries.remove(entry);
    } else {
      entry['deleted'] = true;
      entry['synced'] = false;
    }
  }

  static String? _idOf(Map<String, dynamic> entry) =>
      entry['id'] as String? ?? _tryParse(entry)?.id;

  /// Null for a game this version can't read. Such games stay in storage
  /// untouched instead of breaking the whole history.
  static GameRecord? _tryParse(Map<String, dynamic> entry) {
    try {
      return GameRecord.fromJson(entry);
    } catch (_) {
      return null;
    }
  }
}
