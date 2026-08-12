import 'package:flutter/material.dart';

import '../logic/turn_stats.dart';
import '../models/game.dart';
import '../models/game_record.dart';
import '../state/history_repository.dart';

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

String _modeLabel(GameMode mode) => mode == GameMode.x501 ? '501' : '301';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _repo = HistoryRepository();
  late Future<List<GameRecord>> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.loadAll();
  }

  void _reload() {
    setState(() => _future = _repo.loadAll());
  }

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text('This permanently deletes every saved game. This can\'t be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Clear')),
        ],
      ),
    );
    if (confirmed == true) {
      await _repo.clear();
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          IconButton(
            onPressed: _confirmClear,
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Clear history',
          ),
        ],
      ),
      body: FutureBuilder<List<GameRecord>>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final records = snapshot.data!.reversed.toList();
          if (records.isEmpty) {
            return Center(
              child: Text(
                'No games played yet',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            );
          }
          return ListView.builder(
            itemCount: records.length,
            itemBuilder: (context, index) {
              final record = records[index];
              final winner = record.players.firstWhere(
                (p) => p.isWinner,
                orElse: () => record.players.first,
              );
              return ListTile(
                title: Text('${_modeLabel(record.mode)}${record.doubleIn ? ' · Double In' : ''}'),
                subtitle: Text(_formatDate(record.playedAt)),
                trailing: Text('${winner.name} won', style: const TextStyle(fontWeight: FontWeight.bold)),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => _GameDetailScreen(record: record)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _GameDetailScreen extends StatelessWidget {
  final GameRecord record;

  const _GameDetailScreen({required this.record});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('${_modeLabel(record.mode)} · ${_formatDate(record.playedAt)}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final player in record.players)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(player.name, style: theme.textTheme.titleMedium),
                        Text(
                          player.isWinner ? 'Won' : 'Lost (${player.finalScore} left)',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: player.isWinner ? theme.colorScheme.primary : theme.colorScheme.error,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Builder(
                      builder: (context) {
                        final stats = TurnStats.from(player);
                        return Wrap(
                          spacing: 16,
                          runSpacing: 4,
                          children: [
                            Text('Avg: ${stats.average.toStringAsFixed(1)}'),
                            Text('High: ${stats.highest}'),
                            Text('180s: ${stats.count180s}'),
                            Text('Tons: ${stats.countTons}'),
                            Text('Busts: ${player.bustCount}'),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
