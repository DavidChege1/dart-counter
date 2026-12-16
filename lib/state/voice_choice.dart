import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../voice/offline_speech_listener.dart';
import '../voice/speech_listener.dart';
import '../voice/voice_model.dart';

enum VoiceEngine {
  offline('Offline'),
  phone('Phone\'s own');

  final String label;
  const VoiceEngine(this.label);
}

/// Which speech recognizer this phone uses. Offline unless the player chose
/// otherwise, this build doesn't include it, or it doesn't work here.
class VoiceChoice extends ChangeNotifier {
  static const _engineKey = 'voice_engine';

  /// Loads started but not finished. Stays above zero if loading crashed the
  /// app, so a phone that can't run the model isn't stuck crashing.
  static const _failedLoadsKey = 'voice_failed_loads';
  static const _maxFailedLoads = 2;

  final SpeechListener phone;

  /// Null when this build of the app doesn't include the offline model.
  SpeechListener? offline;
  VoiceEngine _engine = VoiceEngine.phone;

  VoiceChoice({required this.phone, this.offline});

  VoiceEngine get engine => _engine;
  bool get canChoose => offline != null;
  SpeechListener get listener => _engine == VoiceEngine.offline ? offline! : phone;

  /// Finds out whether the offline model is here, and restores the choice.
  Future<void> load() async {
    try {
      if (offline == null && !kIsWeb && await VoiceModel.isBundled()) {
        offline = OfflineSpeechListener();
      }
      final prefs = await SharedPreferences.getInstance();
      final useOffline =
          offline != null &&
          prefs.getString(_engineKey) != VoiceEngine.phone.name &&
          (prefs.getInt(_failedLoadsKey) ?? 0) < _maxFailedLoads;
      _engine = useOffline ? VoiceEngine.offline : VoiceEngine.phone;
      notifyListeners();
    } catch (e) {
      debugPrint('Could not load the voice choice: $e');
    }
  }

  /// Gets the recognizer ready, so the first score isn't kept waiting.
  Future<void> prepare() async {
    if (_engine != VoiceEngine.offline) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_failedLoadsKey, (prefs.getInt(_failedLoadsKey) ?? 0) + 1);
    if (await offline!.prepare()) {
      await prefs.setInt(_failedLoadsKey, 0);
    } else {
      fallBack();
    }
  }

  Future<void> choose(VoiceEngine engine) async {
    if (engine == _engine || engine == VoiceEngine.offline && offline == null) return;
    _engine = engine;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_engineKey, engine.name);
    // Choosing it by hand gives it a fresh chance.
    if (engine == VoiceEngine.offline) await prefs.setInt(_failedLoadsKey, 0);
  }

  /// Uses the phone's own recognizer until the app is next opened, because the
  /// offline one isn't working.
  void fallBack() {
    if (_engine == VoiceEngine.phone) return;
    _engine = VoiceEngine.phone;
    notifyListeners();
  }
}
