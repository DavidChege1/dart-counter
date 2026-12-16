import 'package:shared_preferences/shared_preferences.dart';

/// Remembers who played last on this phone, so the next game starts with the
/// same names filled in.
class LineupRepository {
  static const _key = 'last_lineup';

  Future<List<String>> load() async =>
      (await SharedPreferences.getInstance()).getStringList(_key) ?? const [];

  Future<void> save(List<String> names) async =>
      (await SharedPreferences.getInstance()).setStringList(_key, names);
}
