import 'package:eight_puzzle/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _enterBoard(WidgetTester tester, String digits) async {
  await tester.tap(find.byTooltip('Enter a board'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), digits);
  await tester.tap(find.text('Set board'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('welcome screen starts the game on button tap', (tester) async {
    await tester.pumpWidget(const PuzzleApp());
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Submitted to'), findsOneWidget);
    expect(find.text('Shahid Khan'), findsOneWidget);
    expect(find.text('Shuffle'), findsNothing);
    await tester.tap(find.text('Start Game'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Shuffle'), findsOneWidget);
    expect(find.text('Start Game'), findsNothing);
  });

  testWidgets('app shows board and buttons', (tester) async {
    await tester.pumpWidget(const PuzzleApp(showWelcome: false));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Shuffle'), findsOneWidget);
    expect(find.text('Solve'), findsOneWidget);
    expect(find.text('Moves'), findsOneWidget);
  });

  testWidgets('custom board is applied and reported solved', (tester) async {
    await tester.pumpWidget(const PuzzleApp(showWelcome: false));
    await _enterBoard(tester, '123456780');
    expect(find.text('That board is already solved'), findsOneWidget);
  });

  testWidgets('unsolvable custom board is detected', (tester) async {
    await tester.pumpWidget(const PuzzleApp(showWelcome: false));
    await _enterBoard(tester, '213456780');
    expect(find.textContaining('No solution'), findsOneWidget);
    await tester.tap(find.text('Solve'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('No solution'), findsOneWidget);
  });

  testWidgets('invalid custom board shows an error', (tester) async {
    await tester.pumpWidget(const PuzzleApp(showWelcome: false));
    await tester.tap(find.byTooltip('Enter a board'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '11234567');
    await tester.tap(find.text('Set board'));
    await tester.pumpAndSettle();
    expect(find.textContaining('exactly once'), findsOneWidget);
  });

  testWidgets('tapping a tile that cannot move leaves the board alone', (
    tester,
  ) async {
    await tester.pumpWidget(const PuzzleApp(showWelcome: false));
    await _enterBoard(tester, '123456078'); // blank at index 6
    await tester.tap(find.text('3')); // top-right, not adjacent to the blank
    await tester.pump();
    expect(find.text('Board set. Tap Solve'), findsOneWidget);
    expect(find.text('Moves'), findsOneWidget);
  });

  testWidgets('swiping a tile toward the blank slides it', (tester) async {
    await tester.pumpWidget(const PuzzleApp(showWelcome: false));
    await _enterBoard(
      tester,
      '123456708',
    ); // blank at index 7, tile 7 left of it
    await tester.drag(find.text('7'), const Offset(60, 0));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Keep going'), findsOneWidget);
  });

  testWidgets('swiping a tile away from the blank does nothing', (
    tester,
  ) async {
    await tester.pumpWidget(const PuzzleApp(showWelcome: false));
    await _enterBoard(tester, '123456708');
    await tester.drag(find.text('7'), const Offset(-60, 0));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Keep going'), findsNothing);
  });
}
