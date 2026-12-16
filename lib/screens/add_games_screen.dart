import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/game_summary.dart';
import '../models/dart_group.dart';
import '../state/history_store.dart';

/// Chooses which of this phone's own games to share with [group].
class AddGamesScreen extends StatefulWidget {
  final DartGroup group;

  const AddGamesScreen({super.key, required this.group});

  @override
  State<AddGamesScreen> createState() => _AddGamesScreenState();
}

class _AddGamesScreenState extends State<AddGamesScreen> {
  final Set<String> _chosen = {};

  Future<void> _add() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final text = '${count(_chosen.length, 'game')} added to ${widget.group.name}';
    await context.read<HistoryStore>().move(_chosen, to: widget.group.code);
    messenger.showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final games = context.watch<HistoryStore>().gamesIn(null).reversed.toList();
    final all = games.isNotEmpty && games.every((game) => _chosen.contains(game.id));
    return Scaffold(
      appBar: AppBar(title: Text('Add to ${widget.group.name}')),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text('Everyone in the group will see the names and scores of these games.'),
            ),
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('All games'),
              value: all,
              onChanged: (_) => setState(
                () => all ? _chosen.clear() : _chosen.addAll([for (final g in games) g.id]),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                itemCount: games.length,
                itemBuilder: (context, index) {
                  final game = games[index];
                  final losers = losersOf(game);
                  return CheckboxListTile(
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text('${game.winner.name}${losers.isEmpty ? ' won' : ' beat $losers'}'),
                    subtitle: Text(describeGame(game)),
                    value: _chosen.contains(game.id),
                    onChanged: (on) => setState(
                      () => on! ? _chosen.add(game.id) : _chosen.remove(game.id),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton(
                onPressed: _chosen.isEmpty ? null : _add,
                child: Text(_chosen.isEmpty ? 'Add games' : 'Add ${count(_chosen.length, 'game')}'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
