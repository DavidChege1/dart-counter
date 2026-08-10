import 'package:dart_counter/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the setup screen with 501/301 options', (tester) async {
    await tester.pumpWidget(const DartCounterApp());

    expect(find.text('Dart Counter'), findsOneWidget);
    expect(find.text('501'), findsOneWidget);
    expect(find.text('301'), findsOneWidget);
    expect(find.text('Start Game'), findsOneWidget);
  });

  testWidgets('starting a game shows both players at their starting score', (tester) async {
    await tester.pumpWidget(const DartCounterApp());

    await tester.tap(find.text('Start Game'));
    await tester.pumpAndSettle();

    expect(find.text('Player 1'), findsOneWidget);
    expect(find.text('Player 2'), findsOneWidget);
    expect(find.text('501'), findsWidgets);
  });
}
