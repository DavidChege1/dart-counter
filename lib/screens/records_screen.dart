import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/game_summary.dart';
import '../logic/leaderboard.dart';
import '../models/dart_group.dart';
import '../models/game_record.dart';
import '../state/history_store.dart';
import '../widgets/group_picker.dart';
import '../widgets/player_result_card.dart';
import '../widgets/sync_status_tile.dart';

/// One group's results: who has won the most, and every game played.
class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key});

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  /// Starts on the group being played in. Looking at another one here doesn't
  /// change where the next game is saved.
  late String? _group = context.read<HistoryStore>().selected;

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryStore>();
    final group = history.group(_group);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Records'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Wins'),
              Tab(text: 'Games'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (history.groups.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: GroupPicker(
                  label: 'Show',
                  groups: history.groups,
                  selected: group?.code,
                  onChanged: (code) => setState(() => _group = code),
                ),
              ),
            if (group != null) SyncStatusTile(history: history, group: group),
            Expanded(child: _buildTabs(context, history, group?.code)),
          ],
        ),
      ),
    );
  }

  Widget _buildTabs(BuildContext context, HistoryStore history, String? group) {
    if (!history.isLoaded) {
      return const Center(child: CircularProgressIndicator());
    }
    final games = history.gamesIn(group);
    if (games.isEmpty) {
      return Center(
        child: Text('No games played yet', style: Theme.of(context).textTheme.titleMedium),
      );
    }
    return TabBarView(
      children: [
        _WinsTab(entries: buildLeaderboard(games)),
        _GamesTab(games: games.reversed.toList(), group: group),
      ],
    );
  }
}

class _WinsTab extends StatelessWidget {
  final List<LeaderboardEntry> entries;

  const _WinsTab({required this.entries});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        final leading = entry.rank == 1 && entry.wins > 0;
        final onRed = leading ? theme.colorScheme.onPrimaryContainer : null;
        return Card(
          color: leading ? theme.colorScheme.primaryContainer : null,
          child: ListTile(
            textColor: onRed,
            leading: SizedBox(
              width: 32,
              child: Center(
                child: leading
                    ? const Icon(Icons.emoji_events, color: Colors.amber, size: 32)
                    : Text('${entry.rank}', style: theme.textTheme.titleLarge),
              ),
            ),
            title: Text(entry.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              '${count(entry.games, 'game')} played\n'
              'Average ${entry.average.toStringAsFixed(1)} · Best turn ${entry.bestTurn}',
            ),
            trailing: Text(
              count(entry.wins, 'win'),
              style: theme.textTheme.titleMedium?.copyWith(color: onRed),
            ),
          ),
        );
      },
    );
  }
}

class _GamesTab extends StatelessWidget {
  final List<GameRecord> games;
  final String? group;

  const _GamesTab({required this.games, required this.group});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: games.length,
      itemBuilder: (context, index) {
        final game = games[index];
        final winner = game.winner;
        final others = losersOf(game);
        return ListTile(
          title: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: winner.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                if (others.isNotEmpty) TextSpan(text: ' beat $others'),
              ],
            ),
          ),
          subtitle: Text(describeGame(game)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => _GameDetailScreen(game: game, group: group))),
        );
      },
    );
  }
}

class _GameDetailScreen extends StatelessWidget {
  final GameRecord game;
  final String? group;

  const _GameDetailScreen({required this.game, required this.group});

  Future<void> _confirmDelete(BuildContext context) async {
    final history = context.read<HistoryStore>();
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this game?'),
        content: Text(
          group == null
              ? 'It\'s only on this phone, so it can\'t be brought back.'
              : 'It will be removed for everyone in ${history.group(group)?.name ?? 'the group'}.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    await history.delete(game.id, group: group);
    navigator.pop();
  }

  Future<void> _move(BuildContext context, String? to) async {
    final history = context.read<HistoryStore>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final destination = history.group(to)?.name;
    await history.move([game.id], from: group, to: to);
    messenger.showSnackBar(
      SnackBar(
        content: Text(destination == null ? 'Now on this phone only' : 'Moved to $destination'),
        duration: const Duration(seconds: 2),
      ),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryStore>();
    final others = [
      for (final other in history.groups)
        if (other.code != group) other,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text('${game.winner.name} won'),
        actions: [
          // Moving takes it out of this group, so it needs the same right.
          if (history.canDelete(game.id, group)) ...[
            if (others.isNotEmpty || group != null)
              PopupMenuButton<DartGroup?>(
                icon: const Icon(Icons.drive_file_move_outline),
                tooltip: 'Move game',
                itemBuilder: (_) => [
                  for (final other in others)
                    PopupMenuItem(
                      onTap: () => _move(context, other.code),
                      child: Text('Move to ${other.name}'),
                    ),
                  if (group != null)
                    PopupMenuItem(
                      onTap: () => _move(context, null),
                      child: const Text('Move to this phone only'),
                    ),
                ],
              ),
            IconButton(
              onPressed: () => _confirmDelete(context),
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete game',
            ),
          ],
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(describeGame(game), style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 16),
          for (final player in game.players) PlayerResultCard(player: player),
        ],
      ),
    );
  }
}
