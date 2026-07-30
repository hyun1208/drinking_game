import 'package:drinking_game/src/game/ui/game_description_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows summary and penalty from the manual', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: GameDescriptionBar(gameId: 'nunchi')),
      ),
    );

    expect(find.text('게임 설명'), findsOneWidget);
    expect(find.textContaining('눈치로 숫자를 외치며'), findsOneWidget);
    expect(find.textContaining('벌칙:'), findsOneWidget);
  });

  testWidgets('falls back when manual is missing', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: GameDescriptionBar(gameId: 'unknown-game-id')),
      ),
    );

    expect(find.text('규칙 설명이 준비되어 있습니다.'), findsOneWidget);
  });
}
