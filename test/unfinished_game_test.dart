import 'dart:convert';

import 'package:dart_counter/main.dart';
import 'package:dart_counter/models/dart_group.dart';
import 'package:dart_counter/models/game.dart';
import 'package:dart_counter/state/game_provider.dart';
import 'package:dart_counter/state/history_store.dart';
import 'package:dart_counter/state/voice_choice.dart';
import 'package:dart_counter/update/app_updater.dart';
import 'package:dart_counter/voice/speech_listener.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_cloud.dart';

class _NoSpeech implements SpeechListener {
  @override
  Future<bool> prepare() async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _settle() => Future.delayed(const Duration(milliseconds: 20));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a saved game plays and undoes exactly like the original', () {
    final original = DartGame(mode: GameMode.x301, playerNames: ['Dad', 'Mum'], doubleIn: true)
      ..applyTurnScore(100)
      ..confirmDoubleIn(true)
      ..applyTurnScore(40)
      ..confirmDoubleIn(false)
      ..applyTurnScore(60)
      ..skipToPlayer(0)
      ..bustTurn();
    final copy = DartGame.fromJson(
      jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>,
    );
    expect(copy.toJson(), original.toJson());
    while (original.hasStarted) {
      original.undoLastTurn();
      copy.undoLastTurn();
      expect(copy.toJson(), original.toJson());
    }
    expect(copy.hasStarted, isFalse);
  });

  group('after closing the app', () {
    Future<GameNotifier> reopen() async {
      final notifier = GameNotifier(HistoryStore());
      await _settle();
      return notifier;
    }

    test('the game comes back, as of the last completed turn', () async {
      final before = await reopen()
        ..startGame(mode: GameMode.x301, playerNames: ['Dad', 'Mum'])
        ..applyTurnScore(180)
        ..applyTurnScore(20)
        // Closed while it asks "Finished on a double?"
        ..applyTurnScore(121);
      expect(before.game!.awaitingCheckoutConfirmation, isTrue);
      await _settle();

      final after = await reopen();
      expect(after.unfinished!.players.map((p) => p.score), [121, 281]);
      expect(after.game!.currentPlayer.name, 'Dad');
      after.applyTurnScore(121);
      expect(after.confirmCheckout(true).isCheckout, isTrue);
    });

    test('a won, discarded or untouched game doesn\'t', () async {
      final game = await reopen()
        ..startGame(mode: GameMode.x301, playerNames: ['Dad', 'Mum']);
      await _settle();
      expect((await reopen()).unfinished, isNull);

      game.applyTurnScore(100);
      await _settle();
      expect((await reopen()).unfinished, isNotNull);
      game.endGame();
      await _settle();
      expect((await reopen()).unfinished, isNull);

      game
        ..startGame(mode: GameMode.x301, playerNames: ['Dad', 'Mum'])
        ..applyTurnScore(180)
        ..applyTurnScore(0)
        ..applyTurnScore(121)
        ..confirmCheckout(true);
      await _settle();
      expect((await reopen()).unfinished, isNull);
    });

    test('a saved game that can\'t be read is ignored', () async {
      for (final broken in ['nonsense', '{"game":{"mode":"cricket","players":[]}}']) {
        SharedPreferences.setMockInitialValues({'unfinished_game': broken});
        expect((await reopen()).unfinished, isNull);
      }
    });
  });

  test('undoing a win takes it back from the whole group', () async {
    final server = FakeServer();
    final phone = HistoryStore(connectCloud: () async => FakeCloud(server, 'phone'));
    final other = HistoryStore(connectCloud: () async => FakeCloud(server, 'other'));
    await phone.ready;
    await other.ready;
    final DartGroup family = await phone.createGroup('Family');
    final code = family.code;
    final notifier = GameNotifier(phone)
      ..startGame(mode: GameMode.x301, playerNames: ['Dad', 'Mum'], group: code)
      ..applyTurnScore(180)
      ..applyTurnScore(0)
      ..applyTurnScore(121)
      ..confirmCheckout(true);
    await _settle();
    expect(server.games[code]!.values.single.deleted, isFalse);

    notifier.undoLastTurn();
    await _settle();
    expect(phone.gamesIn(code), isEmpty);
    expect(server.games[code]!.values.single.deleted, isTrue);
    expect(notifier.unfinished!.currentPlayer.score, 121);

    // Mum wins it after all, and that counts once.
    notifier
      ..bustTurn()
      ..applyTurnScore(180)
      ..bustTurn()
      ..applyTurnScore(121)
      ..confirmCheckout(true);
    await _settle();
    expect(phone.gamesIn(code).single.winner.name, 'Mum');

    // Undoing in the rematch must not touch the game before it.
    notifier
      ..rematch()
      ..applyTurnScore(60)
      ..undoLastTurn();
    await _settle();
    expect(phone.gamesIn(code), hasLength(1));
  });

  group('on screen', () {
    Future<void> openApp(WidgetTester tester) async {
      // A small phone.
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        DartCounterApp(
          key: UniqueKey(),
          history: HistoryStore(),
          voice: VoiceChoice(phone: _NoSpeech()),
          updater: AppUpdater(),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    testWidgets('back asks first, and the game can be continued', (tester) async {
      await openApp(tester);
      await tap(tester, 'Start Game');
      await tap(tester, '180');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, 'Keep playing');
      expect(find.text('321'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, 'Leave');
      expect(find.text('Player 1: 321 · Player 2: 501'), findsOneWidget);

      // The same after the app was closed.
      await openApp(tester);
      await tap(tester, 'Continue');
      expect(find.text('321'), findsOneWidget);
      expect(find.byTooltip('Undo last turn'), findsOneWidget);
    });

    testWidgets('nothing is asked before the first turn', (tester) async {
      await openApp(tester);
      await tap(tester, 'Start Game');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Start Game'), findsOneWidget);
      expect(find.text('Continue'), findsNothing);
    });

    testWidgets('a new game doesn\'t replace an unfinished one unasked', (tester) async {
      await openApp(tester);
      await tap(tester, 'Start Game');
      await tap(tester, '180');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, 'Leave');

      await tap(tester, 'Start Game');
      await tap(tester, 'Keep it');
      expect(find.text('Continue'), findsOneWidget);
      await tap(tester, 'Discard');
      await tester.tap(find.widgetWithText(TextButton, 'Discard').last);
      await tester.pumpAndSettle();
      expect(find.text('Continue'), findsNothing);
      await tap(tester, 'Start Game');
      expect(find.byTooltip('Undo last turn'), findsOneWidget);
    });

    testWidgets('a win confirmed by mistake can be undone', (tester) async {
      await openApp(tester);
      await tap(tester, '301');
      await tap(tester, 'Start Game');
      await tap(tester, '180');
      await tap(tester, 'Miss');
      await tester.tap(find.textContaining('Checkout:'));
      await tester.pumpAndSettle();
      await tap(tester, 'Yes');
      expect(find.text('Player 1 wins!'), findsOneWidget);
      await tap(tester, 'Undo this win');
      expect(find.text('121'), findsWidgets);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, 'Leave');
      await tester.tap(find.byTooltip('Records'));
      await tester.pumpAndSettle();
      expect(find.textContaining('win', findRichText: true), findsNothing);
    });
  });
}
