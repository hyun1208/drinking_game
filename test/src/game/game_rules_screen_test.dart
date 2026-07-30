import 'package:drinking_game/src/game/game_catalog.dart';
import 'package:drinking_game/src/game/game_rules_data.dart';
import 'package:drinking_game/src/game/game_rules_screen.dart';
import 'package:drinking_game/src/game/game_play_mode.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every catalog game has a manual', () {
    final ids = gameCatalog.expand((c) => c.gameTypes).map((t) => t.id);
    for (final id in ids) {
      expect(gameManualFor(id), isNotNull, reason: id);
      expect(gameSummaryFor(id), isNotEmpty, reason: id);
      expect(gameRulesFor(id), isNotEmpty, reason: id);
    }
  });

  testWidgets('manual screen shows structured sections', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: GameRulesScreen(
          gameId: 'baskin31',
          title: '31 게임',
          playMode: GamePlayMode.play,
        ),
      ),
    );

    expect(find.text('31 게임 설명서'), findsOneWidget);
    expect(find.text('진행 방법'), findsOneWidget);
    expect(find.text('벌칙'), findsOneWidget);
    expect(find.text('앱에서 하는 방법'), findsOneWidget);
    expect(find.textContaining('목표 숫자'), findsWidgets);
  });

  testWidgets('guide manual shows offline notice', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: GameRulesScreen(
          gameId: 'nunchi',
          title: '눈치게임',
          playMode: GamePlayMode.guide,
        ),
      ),
    );

    expect(find.textContaining('오프라인으로 진행하는 게임입니다'), findsOneWidget);
    expect(find.text('진행 방법'), findsOneWidget);
  });
}
