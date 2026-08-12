import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/game.dart';
import '../state/game_provider.dart';
import 'history_screen.dart';
import 'scoring_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  GameMode _mode = GameMode.x501;
  bool _doubleIn = false;
  final List<TextEditingController> _nameControllers = [
    TextEditingController(text: 'Player 1'),
    TextEditingController(text: 'Player 2'),
  ];

  @override
  void dispose() {
    for (final c in _nameControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _addPlayer() {
    setState(() {
      _nameControllers.add(TextEditingController(text: 'Player ${_nameControllers.length + 1}'));
    });
  }

  void _removePlayer(int index) {
    if (_nameControllers.length <= 2) return;
    setState(() => _nameControllers.removeAt(index).dispose());
  }

  void _startGame() {
    final names = _nameControllers
        .map((c) => c.text.trim().isEmpty ? 'Player' : c.text.trim())
        .toList();
    context.read<GameNotifier>().startGame(mode: _mode, playerNames: names, doubleIn: _doubleIn);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScoringScreen()));
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'Dart Counter',
      applicationVersion: '1.1.0',
      applicationIcon: const SizedBox(
        width: 48,
        height: 48,
        child: Image(image: AssetImage('assets/icon/icon.png')),
      ),
      applicationLegalese: 'Developed by David Chege',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dart Counter'),
        actions: [
          IconButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const HistoryScreen())),
            icon: const Icon(Icons.history),
            tooltip: 'History',
          ),
          IconButton(
            onPressed: _showAbout,
            icon: const Icon(Icons.info_outline),
            tooltip: 'About',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Game', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<GameMode>(
              segments: const [
                ButtonSegment(value: GameMode.x501, label: Text('501')),
                ButtonSegment(value: GameMode.x301, label: Text('301')),
              ],
              selected: {_mode},
              onSelectionChanged: (selected) => setState(() => _mode = selected.first),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Double In'),
              subtitle: const Text('Must hit a double before points count'),
              value: _doubleIn,
              onChanged: (value) => setState(() => _doubleIn = value),
            ),
            const SizedBox(height: 24),
            Text('Players', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: _nameControllers.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _nameControllers[index],
                          decoration: InputDecoration(labelText: 'Player ${index + 1}'),
                        ),
                      ),
                      if (_nameControllers.length > 2)
                        IconButton(
                          onPressed: () => _removePlayer(index),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _addPlayer,
              icon: const Icon(Icons.add),
              label: const Text('Add player'),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: _startGame, child: const Text('Start Game')),
          ],
        ),
      ),
    );
  }
}
