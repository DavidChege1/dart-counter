import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/leaderboard.dart';
import '../models/game.dart';
import '../models/game_record.dart';
import '../state/history_store.dart';
import '../widgets/player_result_card.dart';
import '../widgets/sync_status_tile.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _formatDate(DateTime dt) {
  final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final minute = dt.minute.toString().padLeft(2, '0');
  final period = dt.hour < 12 ? 'AM' : 'PM';
  return '${_months[dt.month - 1]} ${dt.day}, ${dt.year} · $hour:$minute $period';
}

String _describe(GameRecord game) =>
    '${game.mode.label}${game.doubleIn ? ' · Double In' : ''} · ${_formatDate(game.playedAt)}';

String _count(int n, String singular) => '$n $singular${n == 1 ? '' : 's'}';

/// The family's results: who has won the most, and every game played.
class RecordsScreen extends StatelessWidget {
  const RecordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryStore>();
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
            if (history.familyCode != null) SyncStatusTile(history: history),
            Expanded(child: _buildTabs(context, history)),
          ],
        ),
      ),
    );
  }

  Widget _buildTabs(BuildContext context, HistoryStore history) {
    if (!history.isLoaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (history.games.isEmpty) {
      return Center(
        child: Text('No games played yet', style: Theme.of(context).textTheme.titleMedium),
      );
    }
    return TabBarView(
      children: [
        _WinsTab(entries: buildLeaderboard(history.games)),
        _GamesTab(games: history.games.reversed.toList()),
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
        return Card(
          color: leading ? theme.colorScheme.primaryContainer : null,
          child: ListTile(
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
              '${_count(entry.games, 'game')} played\n'
              'Average ${entry.average.toStringAsFixed(1)} · Best turn ${entry.bestTurn}',
            ),
            trailing: Text(_count(entry.wins, 'win'), style: theme.textTheme.titleMedium),
          ),
        );
      },
    );
  }
}

class _GamesTab extends StatelessWidget {
  final List<GameRecord> games;

  const _GamesTab({required this.games});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: games.length,
      itemBuilder: (context, index) {
        final game = games[index];
        final winner = game.winner;
        final others = [
          for (final p in game.players)
            if (!identical(p, winner)) p.name,
        ].join(', ');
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
          subtitle: Text(_describe(game)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => _GameDetailScreen(game: game))),
        );
      },
    );
  }
}

class _GameDetailScreen extends StatelessWidget {
  final GameRecord game;

  const _GameDetailScreen({required this.game});

  Future<void> _confirmDelete(BuildContext context) async {
    final history = context.read<HistoryStore>();
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this game?'),
        content: Text(
          history.familyCode == null
              ? 'It will be removed from your history.'
              : 'It will be removed from the history for everyone in your family.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    await history.delete(game.id);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${game.winner.name} won'),
        actions: [
          IconButton(
            onPressed: () => _confirmDelete(context),
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Delete game',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(_describe(game), style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 16),
          for (final player in game.players) PlayerResultCard(player: player),
        ],
      ),
    );
  }
}
