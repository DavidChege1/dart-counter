import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../cloud/cloud_history.dart';
import '../models/game_record.dart';

/// This phone's own copy of the game history: one JSON string per game under
/// a single SharedPreferences key. It is the source of truth for the UI, so
/// everything works offline; the cloud only ever adds to it.
///
/// Each stored game carries two local flags next to its data: `synced` (the
/// family history has this exact state) and `deleted`. Deleted games are
/// hidden rather than removed, otherwise the next sync would bring them back.
class HistoryRepository {
  static const _key = 'game_history';
  static const _familyKey = 'family_code';

  /// Every change is read-modify-write on one key, so they run one at a time.
  /// Without this, finishing a game mid-sync could lose it.
  Future<void> _queue = Future.value();

  Future<List<GameRecord>> loadAll() async {
    final games = <GameRecord>[];
    for (final entry in await _read()) {
      if (entry['deleted'] == true) continue;
      final game = _tryParse(entry);
      if (game != null) games.add(game);
    }
    return games..sort((a, b) => a.playedAt.compareTo(b.playedAt));
  }

  /// Games whose current state hasn't reached the family history yet.
  Future<List<CloudGame>> loadPending() async {
    final pending = <CloudGame>[];
    for (final entry in await _read()) {
      if (entry['synced'] == true) continue;
      final game = _tryParse(entry);
      if (game != null) pending.add(CloudGame(game, deleted: entry['deleted'] == true));
    }
    return pending;
  }

  Future<void> add(GameRecord record) => _update((entries) => entries.add(record.toJson()));

  Future<void> delete(String id) => _update((entries) {
    for (final entry in entries.where((e) => _idOf(e) == id)) {
      entry['deleted'] = true;
      entry['synced'] = false;
    }
  });

  /// Records that the family history now holds [game] in this state. Ignored
  /// if the game was deleted here while the upload was still under way.
  Future<void> markSynced(CloudGame game) => _update((entries) {
    for (final entry in entries.where((e) => _idOf(e) == game.record.id)) {
      if ((entry['deleted'] == true) == game.deleted) entry['synced'] = true;
    }
  });

  /// Makes every game upload again, for when the phone joins a family.
  Future<void> markAllPending() => _update((entries) {
    for (final entry in entries) {
      entry['synced'] = false;
    }
  });

  /// Adds games from the family history. A delete on either side wins, and
  /// games that exist only on this phone are always kept.
  Future<void> mergeCloud(List<CloudGame> cloudGames) => _update((entries) {
    final byId = {for (final entry in entries) _idOf(entry): entry};
    for (final game in cloudGames) {
      final local = byId[game.record.id];
      if (local == null) {
        entries.add({...game.record.toJson(), 'deleted': game.deleted, 'synced': true});
      } else {
        final deletedHere = local['deleted'] == true;
        local['deleted'] = deletedHere || game.deleted;
        local['synced'] = !deletedHere || game.deleted;
      }
    }
  });

  Future<String?> loadFamilyCode() async =>
      (await SharedPreferences.getInstance()).getString(_familyKey);

  Future<void> saveFamilyCode(String? code) async {
    final prefs = await SharedPreferences.getInstance();
    code == null ? await prefs.remove(_familyKey) : await prefs.setString(_familyKey, code);
  }

  Future<List<Map<String, dynamic>>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    return [
      for (final raw in prefs.getStringList(_key) ?? const <String>[])
        jsonDecode(raw) as Map<String, dynamic>,
    ];
  }

  Future<void> _update(void Function(List<Map<String, dynamic>> entries) change) {
    final result = _queue.then((_) async {
      final entries = await _read();
      change(entries);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, [for (final entry in entries) jsonEncode(entry)]);
    });
    _queue = result.catchError((_) {});
    return result;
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
