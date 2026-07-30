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
    await tester.tap(find.byTooltip('설명서'));
    await tester.pumpAndSettle();

    expect(find.byType(GameRulesScreen), findsOneWidget);
    expect(find.text('눈치게임 설명서'), findsOneWidget);
  });

  testWidgets('only the host gets the end-game action', (tester) async {
    var ended = false;
    await pump(tester, isHost: true, onEndGame: () => ended = true);

    await tester.tap(find.text('게임 종료'));
    expect(ended, isTrue);

    await pump(tester, isHost: false);
    expect(find.text('게임 종료'), findsNothing);
  });
}
