import 'package:drinking_game/src/game/game_rules_screen.dart';
import 'package:drinking_game/src/game/ui/game_play_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required bool isHost,
    VoidCallback? onEndGame,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: GamePlayScaffold(
          gameId: 'nunchi',
          title: '눈치게임',
          isHost: isHost,
          onEndGame: onEndGame ?? () {},
          body: const Text('게임 본문'),
        ),
      ),
    );
  }

  testWidgets('opens the manual from the play app bar', (tester) async {
    await pump(tester, isHost: false);

    expect(find.text('눈치게임'), findsOneWidget);
    expect(find.text('게임 설명'), findsOneWidget);
    await tester.tap(find.byTooltip('설명서'));
    await tester.pumpAndSettle();

    expect(find.byType(GameRulesScreen), findsOneWidget);
    expect(find.text('눈치게임 설명서'), findsOneWidget);
  });

  testWidgets('only the host gets the 대기실로 action', (tester) async {
    await pump(tester, isHost: true);
    expect(find.text('대기실로'), findsOneWidget);
    expect(find.text('게임 종료'), findsNothing);

    await pump(tester, isHost: false);
    expect(find.text('대기실로'), findsNothing);
  });

  testWidgets('cancelling 대기실로 keeps the game and does not call onEndGame', (tester) async {
    var ended = false;
    await pump(tester, isHost: true, onEndGame: () => ended = true);

    await tester.tap(find.text('대기실로'));
    await tester.pumpAndSettle();

    expect(find.text('게임을 중단하고 대기실로 돌아갈까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();

    expect(ended, isFalse);
    expect(find.text('게임 본문'), findsOneWidget);
  });

  testWidgets('confirming 대기실로 calls onEndGame', (tester) async {
    var ended = false;
    await pump(tester, isHost: true, onEndGame: () => ended = true);

    await tester.tap(find.text('대기실로'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    expect(ended, isTrue);
  });
}
