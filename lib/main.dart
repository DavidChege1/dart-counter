import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'cloud/firestore_history.dart';
import 'screens/setup_screen.dart';
import 'state/game_provider.dart';
import 'state/history_store.dart';
import 'state/voice_choice.dart';
import 'voice/speech_listener.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    DartCounterApp(
      history: HistoryStore(connectCloud: FirestoreHistory.connect),
      voice: VoiceChoice(phone: PhoneSpeechListener())..load(),
    ),
  );
}

class DartCounterApp extends StatelessWidget {
  final HistoryStore history;
  final VoiceChoice voice;

  const DartCounterApp({super.key, required this.history, required this.voice});

  static ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: Colors.red, brightness: brightness),
    useMaterial3: true,
  );

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: history),
        ChangeNotifierProvider.value(value: voice),
        ChangeNotifierProvider(create: (_) => GameNotifier(history)),
      ],
      child: MaterialApp(
        title: 'Dart Counter',
        // Follows the phone's light or dark setting.
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: const SetupScreen(),
      ),
    );
  }
}
