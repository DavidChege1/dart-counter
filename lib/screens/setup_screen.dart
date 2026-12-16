import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../logic/player_names.dart';
import '../models/game.dart';
import '../state/game_provider.dart';
import '../state/history_store.dart';
import '../state/lineup_repository.dart';
import '../update/app_updater.dart';
import '../widgets/group_picker.dart';
import '../widgets/unfinished_game_card.dart';
import '../widgets/update_card.dart';
import 'groups_screen.dart';
import 'records_screen.dart';
import 'scoring_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _lineup = LineupRepository();
  late final AppLifecycleListener _lifecycle;
  GameMode _mode = GameMode.x501;
  bool _doubleIn = false;

  /// One per player, in throwing order. Blank means "Player 1", "Player 2"...
  final List<TextEditingController> _names = [TextEditingController(), TextEditingController()];

  @override
  void initState() {
    super.initState();
    _restoreLineup();
    _lifecycle = AppLifecycleListener(onResume: _checkForUpdate);
    _checkForUpdate();
  }

  void _checkForUpdate() {
    if (!kIsWeb) context.read<AppUpdater>().check();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _restoreLineup() async {
    final saved = await _lineup.load();
    if (!mounted || saved.length < 2) return;
    final untouched = _names.length == 2 && _names.every((c) => c.text.isEmpty);
    if (!untouched) return;
    setState(() {
      for (var i = 0; i < saved.length; i++) {
        if (i == _names.length) _names.add(TextEditingController());
        _names[i].text = saved[i];
      }
    });
  }

  void _addPlayer([String name = '']) {
    setState(() => _names.add(TextEditingController(text: name)));
  }

  void _removePlayer(int index) {
    if (_names.length <= 2) return;
    final removed = _names[index];
    setState(() => _names.removeAt(index));
    // Its text field only lets go of it once the rebuild is done.
    WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
  }

  void _movePlayer(int from, int to) {
    setState(() => _names.insert(to, _names.removeAt(from)));
  }

  /// Puts a saved player in the first empty spot, or adds one.
  void _pickPlayer(String name) {
    for (final c in _names) {
      if (c.text.trim().isEmpty) {
        setState(() => c.text = name);
        return;
      }
    }
    _addPlayer(name);
  }

  Future<void> _startGame() async {
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    // Use the saved spelling, so "dad" adds to Dad's record.
    final history = context.read<HistoryStore>();
    final saved = {
      for (final name in knownPlayers(history.gamesIn(history.selected))) playerKey(name): name,
    };
    final names = <String>[];
    final lineup = <String>[];
    for (final (i, controller) in _names.indexed) {
      final typed = tidyName(controller.text);
      final name = typed.isEmpty ? 'Player ${i + 1}' : saved[playerKey(typed)] ?? typed;
      if (names.any((other) => playerKey(other) == playerKey(name))) {
        messenger.showSnackBar(
          SnackBar(content: Text('$name is in the list twice. Give each player a different name.')),
        );
        return;
      }
      names.add(name);
      lineup.add(typed.isEmpty ? '' : name);
    }
    final notifier = context.read<GameNotifier>();
    if (notifier.unfinished != null && !await confirmDiscard(context)) return;
    if (!mounted) return;
    _lineup.save(lineup);
    notifier.startGame(
      mode: _mode,
      playerNames: names,
      doubleIn: _doubleIn,
      group: history.selected,
    );
    _openGame();
  }

  void _openGame() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScoringScreen()));
  }

  Future<void> _showAbout() async {
    final version = (await PackageInfo.fromPlatform()).version;
    if (!mounted) return;
    showAboutDialog(
      context: context,
      applicationName: 'Dart Counter',
      applicationVersion: version,
      applicationIcon: const SizedBox(
        width: 48,
        height: 48,
        child: Image(image: AssetImage('assets/icon/icon.png')),
      ),
      applicationLegalese:
          'Developed by David Chege\n\n'
          'Offline voice uses Parakeet TDT-CTC 110M by NVIDIA (CC BY 4.0), '
          'converted by the sherpa-onnx project.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium;
    final history = context.watch<HistoryStore>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dart Counter'),
        actions: [
          IconButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const RecordsScreen())),
            icon: const Icon(Icons.emoji_events_outlined),
            tooltip: 'Records',
          ),
          IconButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const GroupsScreen())),
            icon: const Icon(Icons.groups),
            tooltip: 'Groups',
          ),
          IconButton(
            onPressed: _showAbout,
            icon: const Icon(Icons.info_outline),
            tooltip: 'About',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    UnfinishedGameCard(onContinue: _openGame),
                    const UpdateCard(),
                    Text('Game', style: titleStyle),
                    const SizedBox(height: 8),
                    SegmentedButton<GameMode>(
                      segments: [
                        for (final mode in GameMode.values)
                          ButtonSegment(value: mode, label: Text(mode.label)),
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
                    if (history.groups.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      GroupPicker(
                        label: 'Save to',
                        groups: history.groups,
                        selected: history.selected,
                        onChanged: history.select,
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text('Players', style: titleStyle),
                    _buildPlayers(),
                    _buildSavedPlayers(history),
                    TextButton.icon(
                      onPressed: _addPlayer,
                      icon: const Icon(Icons.add),
                      label: const Text('Add player'),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton(onPressed: _startGame, child: const Text('Start Game')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayers() {
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: _names.length,
      onReorderItem: _movePlayer,
      itemBuilder: (context, index) => Padding(
        key: ObjectKey(_names[index]),
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _names[index],
                textCapitalization: TextCapitalization.words,
                // Keeps the saved names below in step with what's typed.
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: 'Player ${index + 1}'),
              ),
            ),
            if (_names.length > 2)
              IconButton(
                onPressed: () => _removePlayer(index),
                icon: const Icon(Icons.remove_circle_outline),
                tooltip: 'Remove player',
              ),
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(
                  Icons.drag_handle,
                  semanticLabel: 'Drag to change who throws first',
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Everyone who has played in this group and isn't in this game yet.
  Widget _buildSavedPlayers(HistoryStore history) {
    final playing = {for (final c in _names) playerKey(c.text)};
    final others = [
      for (final name in knownPlayers(history.gamesIn(history.selected)))
        if (!playing.contains(playerKey(name))) name,
    ];
    if (others.isEmpty) return const SizedBox(height: 8);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Wrap(
        spacing: 8,
        children: [
          for (final name in others)
            ActionChip(
              avatar: const Icon(Icons.person_add_alt),
              label: Text(name),
              onPressed: () => _pickPlayer(name),
            ),
        ],
      ),
    );
  }
}
