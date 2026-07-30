import 'package:drinking_game/src/game/game_category_screen.dart';
import 'package:drinking_game/src/game/game_type_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows all 4 categories as available', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: GameCategoryScreen(code: '123456')),
    );

    expect(find.text('카드게임'), findsOneWidget);
    expect(find.text('말하기·맞추기'), findsOneWidget);
    expect(find.text('반응·순발력'), findsOneWidget);
    expect(find.text('회전·룰렛배정'), findsOneWidget);
    expect(find.text('준비중'), findsNothing);
  });

  testWidgets('tapping 반응·순발력 opens the game type screen', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: GameCategoryScreen(code: '123456')),
    );

    await tester.tap(find.text('반응·순발력'));
    await tester.pumpAndSettle();

    expect(find.byType(GameTypeScreen), findsOneWidget);
    expect(find.text('31 게임'), findsOneWidget);
  });

  testWidgets('tapping 카드게임 opens the game type screen', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: GameCategoryScreen(code: '123456')),
    );

    await tester.tap(find.text('카드게임'));
    await tester.pumpAndSettle();

    expect(find.byType(GameTypeScreen), findsOneWidget);
  });
}
