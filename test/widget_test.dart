import 'dart:convert';

import 'package:dart_counter/cloud/cloud_history.dart';
import 'package:dart_counter/main.dart';
import 'package:dart_counter/models/dart_group.dart';
import 'package:dart_counter/models/game.dart';
import 'package:dart_counter/models/game_record.dart';
import 'package:dart_counter/state/history_store.dart';
import 'package:dart_counter/state/voice_choice.dart';
import 'package:dart_counter/update/app_updater.dart';
import 'package:dart_counter/voice/speech_listener.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:wakelock_plus_platform_interface/wakelock_plus_platform_interface.dart';

import 'fake_cloud.dart';

String _savedGame(String winner, String loser) => jsonEncode(
  GameRecord(
    playedAt: DateTime(2026, 8, 12, 19, 5),
    mode: GameMode.x301,
    doubleIn: false,
    players: [
      PlayerResult(name: winner, turns: const [180, 121], bustCount: 0, finalScore: 0, isWinner: true),
      PlayerResult(name: loser, turns: const [60], bustCount: 0, finalScore: 241, isWinner: false),
    ],
  ).toJson(),
);

class _RefusingWakelock extends WakelockPlusPlatformInterface {
  final List<bool> asked = [];

  @override
  Future<void> toggle({required bool enable}) async {
    asked.add(enable);
    throw Exception('Wake Lock permission request denied');
  }
}

/// Answers each listen with the next scripted outcome.
class FakeSpeech implements SpeechListener {
  final List<SpeechOutcome> script;
  final bool works;
  FakeSpeech(this.script, {this.works = true});

  @override
  Future<SpeechOutcome> listen({
    required void Function(String) onWords,
    void Function()? onProcessing,
  }) async => script.removeAt(0);

  @override
  Future<void> finish() async {}

  @override
  Future<bool> prepare() async => works;

  @override
  Future<void> cancel() async {}
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> openApp(WidgetTester tester, {
    List<SpeechOutcome> speech = const [],
    VoiceChoice? voice,
    HistoryStore? history,
  }) async {
    // A small phone.
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      DartCounterApp(
        history: history ?? HistoryStore(),
        voice: voice ?? VoiceChoice(phone: FakeSpeech([...speech])),
        updater: AppUpdater(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Wins a 301 game for whoever throws first.
  Future<void> winGame(WidgetTester tester) async {
    await tester.tap(find.text('180'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Miss'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Checkout:'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the setup screen with 501/301 options', (tester) async {
    await openApp(tester);

    expect(find.text('Dart Counter'), findsOneWidget);
    expect(find.text('501'), findsOneWidget);
    expect(find.text('301'), findsOneWidget);
    expect(find.text('Start Game'), findsOneWidget);
  });

  testWidgets('a device that won\'t keep its screen on can still play', (tester) async {
    final original = wakelockPlusPlatformInstance;
    final refusing = _RefusingWakelock();
    wakelockPlusPlatformInstance = refusing;
    addTearDown(() => wakelockPlusPlatformInstance = original);
    await openApp(tester);
    await tester.tap(find.text('Start Game'));
    await tester.pumpAndSettle();
    expect(refusing.asked, [true]);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(refusing.asked, [true, false]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('starting a game without names uses Player 1 and Player 2', (tester) async {
    await openApp(tester);
    await tester.tap(find.text('Start Game'));
    await tester.pumpAndSettle();

    expect(find.text('Player 1'), findsOneWidget);
    expect(find.text('Player 2'), findsOneWidget);
    expect(find.text('501'), findsWidgets);
  });

  testWidgets('saved players are one tap away and records add up', (tester) async {
    SharedPreferences.setMockInitialValues({
      'game_history': [_savedGame('Dad', 'Mum')],
    });
    await openApp(tester);

    await tester.tap(find.text('301'));
    await tester.tap(find.widgetWithText(ActionChip, 'Dad'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ActionChip, 'Dad'), findsNothing);
    // Typed by hand in another style, but still the same person.
    await tester.enterText(find.byType(TextField).last, 'mum');
    await tester.tap(find.text('Start Game'));
    await tester.pumpAndSettle();
    expect(find.text('Mum'), findsOneWidget);

    await winGame(tester);
    expect(find.text('Dad wins!'), findsOneWidget);
    await tester.tap(find.text('New game'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Dad'), findsOneWidget);

    await tester.tap(find.byTooltip('Records'));
    await tester.pumpAndSettle();
    expect(find.text('2 wins'), findsOneWidget);
    expect(find.text('0 wins'), findsOneWidget);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    expect(find.text('Dad beat Mum', findRichText: true), findsNWidgets(2));
  });

  testWidgets('a rematch keeps the players and passes on the first throw', (tester) async {
    SharedPreferences.setMockInitialValues({
      'last_lineup': ['Dad', 'Mum'],
    });
    await openApp(tester);
    await tester.tap(find.text('301'));
    await tester.tap(find.text('Start Game'));
    await tester.pumpAndSettle();
    await winGame(tester);
    expect(find.text('Dad wins!'), findsOneWidget);

    await tester.tap(find.text('Rematch'));
    await tester.pumpAndSettle();
    await winGame(tester);
    expect(find.text('Mum wins!'), findsOneWidget);
  });

  group('voice', () {
    Future<void> startGame(WidgetTester tester, List<SpeechOutcome> speech, {String mode = '301'}) async {
      SharedPreferences.setMockInitialValues({
        'last_lineup': ['Dad', 'Mum'],
      });
      await openApp(tester, speech: speech);
      await tester.tap(find.text(mode));
      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();
    }

    Future<void> tapMic(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Say your score'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('shows the sum, then scores it without another tap', (tester) async {
      await startGame(tester, const [SpeechHeard(['40 plus 12'])]);
      await tapMic(tester);
      expect(find.text('52'), findsOneWidget);
      expect(find.text('40 + 12'), findsOneWidget);
      expect(find.text('249'), findsNothing);

      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('249'), findsOneWidget); // 301 - 52
      expect(find.text('Start Game'), findsNothing);
    });

    testWidgets('cancelling scores nothing', (tester) async {
      await startGame(tester, const [SpeechHeard(['60'])]);
      await tapMic(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('241'), findsNothing);
      expect(find.byTooltip('Say your score'), findsOneWidget);
    });

    testWidgets('a swipe away near the end of the countdown scores nothing', (tester) async {
      await startGame(tester, const [SpeechHeard(['60'])]);
      await tapMic(tester);
      await tester.pump(const Duration(milliseconds: 2000));
      await tester.tapAt(const Offset(180, 20));
      await tester.pumpAndSettle();

      expect(find.text('241'), findsNothing);
      expect(find.byTooltip('Say your score'), findsOneWidget);
    });

    testWidgets('a mishearing can be said again', (tester) async {
      await startGame(tester, const [
        SpeechHeard(['pass the darts']),
        SpeechHeard(['16']),
        SpeechHeard(['60']),
      ]);
      await tapMic(tester);
      expect(find.textContaining('pass the darts'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();
      expect(find.text('16'), findsOneWidget);
      await tester.tap(find.text('Say it again'));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Correct'));
      await tester.pumpAndSettle();

      expect(find.text('241'), findsOneWidget);
    });

    testWidgets('bust and undo work by voice', (tester) async {
      await startGame(tester, const [
        SpeechHeard(['bust']),
        SpeechHeard(['180']),
        SpeechHeard(['miss']),
        SpeechHeard(['bust']),
        SpeechHeard(['undo']),
      ]);
      await tapMic(tester);
      expect(find.textContaining('can\'t bust with 301 left'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('121'), findsOneWidget);
      await tapMic(tester);
      await tester.pumpAndSettle();
      expect(find.text('121'), findsNWidgets(2)); // Dad's turn again
      await tapMic(tester);
      await tester.pumpAndSettle();
      expect(find.text('301'), findsNWidgets(3)); // title, Mum's tile, Mum's turn
      await tapMic(tester);
      await tester.pumpAndSettle();
      expect(find.text('121'), findsNWidgets(2));
    });

    test('starts on offline voice when it\'s included', () async {
      SharedPreferences.setMockInitialValues({});
      final voice = VoiceChoice(phone: FakeSpeech([]), offline: FakeSpeech([]));
      await voice.load();
      expect(voice.engine, VoiceEngine.offline);
    });

    test('keeps the phone\'s own recognizer once chosen', () async {
      SharedPreferences.setMockInitialValues({});
      final voice = VoiceChoice(phone: FakeSpeech([]), offline: FakeSpeech([]));
      await voice.load();
      await voice.choose(VoiceEngine.phone);
      await voice.load();
      expect(voice.engine, VoiceEngine.phone);
    });

    test('stops trying offline voice after two failed loads, until chosen again', () async {
      SharedPreferences.setMockInitialValues({});
      VoiceChoice open() =>
          VoiceChoice(phone: FakeSpeech([]), offline: FakeSpeech([], works: false));
      for (var i = 0; i < 2; i++) {
        final voice = open();
        await voice.load();
        expect(voice.engine, VoiceEngine.offline);
        await voice.prepare();
        expect(voice.engine, VoiceEngine.phone);
      }
      final voice = open();
      await voice.load();
      expect(voice.engine, VoiceEngine.phone);
      await voice.choose(VoiceEngine.offline);
      await voice.load();
      expect(voice.engine, VoiceEngine.offline);
    });

    test('a good load clears earlier failures', () async {
      SharedPreferences.setMockInitialValues({'voice_failed_loads': 1});
      final voice = VoiceChoice(phone: FakeSpeech([]), offline: FakeSpeech([]));
      await voice.load();
      await voice.prepare();
      expect((await SharedPreferences.getInstance()).getInt('voice_failed_loads'), 0);
    });

    testWidgets('falls back to the phone\'s own while listening', (tester) async {
      SharedPreferences.setMockInitialValues({
        'last_lineup': ['Dad', 'Mum'],
      });
      final voice = VoiceChoice(
        phone: FakeSpeech([const SpeechHeard(['26'])]),
        offline: FakeSpeech([const SpeechFailed(SpeechProblem.unavailable)]),
      );
      await voice.load();
      await openApp(tester, voice: voice);
      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();
      await tapMic(tester);
      await tester.pumpAndSettle();

      expect(voice.engine, VoiceEngine.phone);
      expect(find.text('475'), findsOneWidget); // 501 - 26
    });

    testWidgets('switches to the offline recognizer and remembers it', (tester) async {
      SharedPreferences.setMockInitialValues({
        'last_lineup': ['Dad', 'Mum'],
        'voice_engine': 'phone',
      });
      final voice = VoiceChoice(
        phone: FakeSpeech([const SpeechFailed(SpeechProblem.noInternet)]),
        offline: FakeSpeech([const SpeechHeard(['26'])]),
      );
      await voice.load();
      await openApp(tester, voice: voice);
      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();
      await tapMic(tester);
      await tester.tap(find.text('Offline'));
      await tester.pumpAndSettle();

      expect(find.text('475'), findsOneWidget); // 501 - 26
      final restarted = VoiceChoice(phone: FakeSpeech([]), offline: FakeSpeech([]));
      await restarted.load();
      expect(restarted.engine, VoiceEngine.offline);
    });

    testWidgets('offers no switch when the offline model isn\'t included', (tester) async {
      await startGame(tester, const [SpeechFailed(SpeechProblem.nothingHeard)]);
      await tapMic(tester);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Offline'), findsNothing);
    });

    testWidgets('explains a missing microphone permission', (tester) async {
      await startGame(tester, const [SpeechFailed(SpeechProblem.noPermission)]);
      await tapMic(tester);
      expect(find.textContaining('needs the microphone'), findsOneWidget);
    });
  });

  group('groups', () {
    late FakeServer server;
    setUp(() => server = FakeServer());

    HistoryStore store([String phone = 'me']) =>
        HistoryStore(connectCloud: () async => FakeCloud(server, phone));

    testWidgets('without groups, nothing about them gets in the way', (tester) async {
      await openApp(tester, history: store());
      expect(find.text('Save to'), findsNothing);
      await tester.tap(find.byTooltip('Records'));
      await tester.pumpAndSettle();
      expect(find.text('Show'), findsNothing);
    });

    testWidgets('create a group, share its code, choose old games and play in it', (tester) async {
      SharedPreferences.setMockInitialValues({
        'game_history': [_savedGame('Dad', 'Mum'), _savedGame('Guest', 'Sam')],
        'last_lineup': ['Dad', 'Mum'],
      });
      final history = store();
      await openApp(tester, history: history);
      await tester.tap(find.byTooltip('Groups'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create a group'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Give the group a name.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Family');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      final code = history.groups.single.code;
      expect(find.text('All games are saved to Family'), findsOneWidget);
      expect(find.text('Copy code'), findsOneWidget);
      expect(server.games[code], isEmpty);

      await tester.tap(find.text('Add games from this phone'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dad beat Mum'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add 1 game'));
      await tester.pumpAndSettle();
      expect(server.games[code]!.length, 1);
      expect(history.gamesIn(null).single.winner.name, 'Guest');
      // The message would cover the Start Game button.
      await tester.pump(const Duration(seconds: 3));

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('1 game'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Save to'), findsOneWidget);
      expect(find.text('Family'), findsOneWidget);

      await tester.tap(find.text('301'));
      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();
      await winGame(tester);
      await tester.tap(find.text('Rematch'));
      await tester.pumpAndSettle();
      await winGame(tester);
      expect(server.games[code]!.length, 3);
    });

    testWidgets('records are kept apart for each group', (tester) async {
      SharedPreferences.setMockInitialValues({
        'game_history': [_savedGame('Guest', 'Sam')],
      });
      final history = store();
      await openApp(tester, history: history);
      final code = (await history.createGroup('Friends')).code;
      await history.add(
        GameRecord.fromJson(jsonDecode(_savedGame('Alice', 'Bob')) as Map<String, dynamic>),
        group: code,
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ActionChip, 'Alice'), findsOneWidget);
      expect(find.widgetWithText(ActionChip, 'Guest'), findsNothing);

      await tester.tap(find.byTooltip('Records'));
      await tester.pumpAndSettle();
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Guest'), findsNothing);
      await tester.tap(find.text('Friends'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('This phone only').last);
      await tester.pumpAndSettle();
      expect(find.text('Guest'), findsOneWidget);
      expect(find.text('Alice'), findsNothing);
      expect(history.selected, code);
    });

    testWidgets('someone else\'s game has no delete or move button', (tester) async {
      final game = GameRecord.fromJson(
        jsonDecode(_savedGame('Zoe', 'Yan')) as Map<String, dynamic>,
      );
      const code = 'AAAABBBBCCCCDDDD';
      server.groups[code] = const DartGroup(code: code, name: 'Friends', owner: 'other');
      server.games[code] = {game.id: CloudGame(game, savedBy: 'other')};
      final history = store();
      await openApp(tester, history: history);
      await tester.tap(find.byTooltip('Groups'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Join with a code'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'aaaa-bbbb-cccc-dddd');
      await tester.tap(find.text('Join'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      Future<void> openFirstGame() async {
        await tester.tap(find.byTooltip('Records'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Games'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(ListTile).last);
        await tester.pumpAndSettle();
      }

      await openFirstGame();
      expect(find.text('Zoe won'), findsOneWidget);
      expect(find.byTooltip('Delete game'), findsNothing);
      expect(find.byTooltip('Move game'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // My own game there can be moved out.
      await history.delete(game.id, group: code);
      await history.add(
        GameRecord.fromJson(jsonDecode(_savedGame('Me', 'Yan')) as Map<String, dynamic>),
        group: code,
      );
      await tester.pumpAndSettle();
      await openFirstGame();
      await tester.tap(find.byTooltip('Move game'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to this phone only'));
      await tester.pumpAndSettle();
      expect(history.gamesIn(code), isEmpty);
      expect(history.gamesIn(null).single.winner.name, 'Me');
    });

    testWidgets('leaving a group asks first, then goes back', (tester) async {
      final history = store();
      await openApp(tester, history: history);
      await history.createGroup('Friends');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Groups'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Friends'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave group'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(history.groups, isEmpty);
      expect(find.text('Create a group'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('the same person can\'t be in a game twice', (tester) async {
    SharedPreferences.setMockInitialValues({
      'last_lineup': ['Dad', 'dad'],
    });
    await openApp(tester);
    await tester.tap(find.text('Start Game'));
    await tester.pump();

    expect(find.textContaining('in the list twice'), findsOneWidget);
  });
}
