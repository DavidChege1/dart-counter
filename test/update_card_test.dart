import 'package:dart_counter/theme.dart';
import 'package:dart_counter/update/app_updater.dart';
import 'package:dart_counter/update/release.dart';
import 'package:dart_counter/widgets/update_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeUpdater extends AppUpdater {
  UpdateStatus now = UpdateStatus.none;
  final calls = <String>[];

  @override
  UpdateStatus get status => now;
  @override
  double get progress => 0.426;
  @override
  Release get release =>
      Release(version: '1.5.0', apk: 'a.apk', size: 185 * 1024 * 1024, sha256: '');
  @override
  Future<void> download() async => calls.add('download');
  @override
  Future<void> install() async => calls.add('install');
  @override
  void later() => calls.add('later');
  @override
  void cancel() => calls.add('cancel');

  void show(UpdateStatus status) {
    now = status;
    notifyListeners();
  }
}

void main() {
  testWidgets('offers what makes sense at each step', (tester) async {
    final updater = _FakeUpdater();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppUpdater>.value(
        value: updater,
        child: MaterialApp(theme: DartTheme.light, home: const Scaffold(body: UpdateCard())),
      ),
    );
    expect(find.byType(Card), findsNothing);

    Future<void> press(UpdateStatus status, String text, String button) async {
      updater.show(status);
      await tester.pump();
      expect(find.textContaining(text), findsOneWidget);
      await tester.tap(find.text(button));
    }

    await press(UpdateStatus.available, '185 MB', 'Update');
    await press(UpdateStatus.available, '1.5.0 is out', 'Later');
    await press(UpdateStatus.downloading, '42%', 'Cancel');
    await press(UpdateStatus.ready, 'games and groups stay', 'Install');
    await press(UpdateStatus.failed, 'didn\'t work', 'Try again');
    expect(updater.calls, ['download', 'later', 'cancel', 'install', 'download']);
  });
}
