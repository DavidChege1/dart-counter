import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/game_record.dart';

/// Persists completed games as one JSON string per game under a single
/// SharedPreferences key. Simple on purpose: at the scale this app runs at
/// (a personal/friend-group scorekeeper), a full embedded database would
/// just be schema upkeep with no real benefit.
class HistoryRepository {
  static const _key = 'game_history';

  Future<List<GameRecord>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? const [];
    return raw
        .map((s) => GameRecord.fromJson(jsonDecode(s) as Map<String, dynamic>))
        .toList();
  }

  Future<void> add(GameRecord record) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? const [];
    await prefs.setStringList(_key, [...raw, jsonEncode(record.toJson())]);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
