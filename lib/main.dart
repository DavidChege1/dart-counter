import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/setup_screen.dart';
import 'state/game_provider.dart';

void main() {
  runApp(const DartCounterApp());
}

class DartCounterApp extends StatelessWidget {
  const DartCounterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => GameNotifier(),
      child: MaterialApp(
        title: 'Dart Counter',
        theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.red), useMaterial3: true),
        home: const SetupScreen(),
      ),
    );
  }
}
