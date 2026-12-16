import '../models/game.dart';
import '../models/game_record.dart';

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

/// `301 · Double In · Aug 12, 2026 · 7:05 PM`
String describeGame(GameRecord game) =>
    '${game.mode.label}${game.doubleIn ? ' · Double In' : ''} · ${_formatDate(game.playedAt)}';

/// `Mum, Sam`: everyone but the winner.
String losersOf(GameRecord game) => [
  for (final p in game.players)
    if (!identical(p, game.winner)) p.name,
].join(', ');

String count(int n, String singular) => '$n $singular${n == 1 ? '' : 's'}';
