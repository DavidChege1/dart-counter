import 'package:dart_counter/logic/leaderboard.dart';
import 'package:dart_counter/logic/player_names.dart';
import 'package:dart_counter/models/game.dart';
import 'package:dart_counter/models/game_record.dart';
import 'package:flutter_test/flutter_test.dart';

PlayerResult _player(String name, {bool won = false, List<int> turns = const [60], int busts = 0}) =>
    PlayerResult(
      name: name,
      turns: turns,
      bustCount: busts,
      finalScore: won ? 0 : 100,
      isWinner: won,
    );

GameRecord _game(List<PlayerResult> players) => GameRecord(
  playedAt: DateTime(2026),
  mode: GameMode.x301,
  doubleIn: false,
  players: players,
);

void main() {
  group('buildLeaderboard', () {
    test('is empty without games', () => expect(buildLeaderboard([]), isEmpty));

    test('counts one person\'s games together however the name was typed', () {
      final board = buildLeaderboard([
        _game([_player('dad ', won: true), _player('Mum')]),
        _game([_player('DAD', won: true), _player('Mum')]),
        _game([_player('Dad'), _player('Mum', won: true)]),
      ]);

      expect([for (final e in board) (e.rank, e.name, e.wins, e.games)], [
        (1, 'Dad', 2, 3),
        (2, 'Mum', 1, 3),
      ]);
    });

    test('works out average and best turn across all games', () {
      final board = buildLeaderboard([
        _game([_player('Dad', won: true, turns: [180, 60], busts: 1), _player('Mum')]),
        _game([_player('Dad', turns: [20]), _player('Mum', won: true)]),
      ]);
      final dad = board.firstWhere((e) => e.name == 'Dad');

      expect(dad.average, 65); // 260 points over 4 turns
      expect(dad.bestTurn, 180);
    });

    test('equal wins share a rank, with fewer games listed first', () {
      final board = buildLeaderboard([
        _game([_player('Dad', won: true), _player('Mum')]),
        _game([_player('Mum', won: true), _player('Sam')]),
      ]);

      expect([for (final e in board) (e.rank, e.name)], [(1, 'Dad'), (1, 'Mum'), (3, 'Sam')]);
    });
  });

  group('knownPlayers', () {
    test('lists real names once, most games first, in their latest spelling', () {
      final names = knownPlayers([
        _game([_player('mum', won: true), _player('Player 2')]),
        _game([_player('Dad', won: true), _player('Mum')]),
      ]);

      expect(names, ['Mum', 'Dad']);
    });
  });
}
