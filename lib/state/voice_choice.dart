import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../voice/offline_speech_listener.dart';
import '../voice/speech_listener.dart';
import '../voice/voice_model.dart';

enum VoiceEngine {
  phone('Phone\'s own'),
  offline('Offline');

  final String label;
  const VoiceEngine(this.label);
}

/// Which speech recognizer this phone uses, remembered between games.
class VoiceChoice extends ChangeNotifier {
  static const _key = 'voice_engine';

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
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      if (offline != null && saved == VoiceEngine.offline.name) _use(VoiceEngine.offline);
      notifyListeners();
    } catch (e) {
      debugPrint('Could not load the voice choice: $e');
    }
  }

  Future<void> choose(VoiceEngine engine) async {
    if (engine == _engine || engine == VoiceEngine.offline && offline == null) return;
    await listener.cancel();
    _use(engine);
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(_key, engine.name);
  }

  void _use(VoiceEngine engine) {
    _engine = engine;
    if (listener case final OfflineSpeechListener offline) offline.prepare();
  }
}
