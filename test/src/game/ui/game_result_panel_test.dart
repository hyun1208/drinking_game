import 'package:drinking_game/src/game/ui/game_result_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget panel) {
    return tester.pumpWidget(MaterialApp(home: Scaffold(body: panel)));
  }

  testWidgets('host sees the return-to-lobby button', (tester) async {
    var returned = false;
    await pump(
      tester,
      GameResultPanel(
        loserName: '민수',
        isHost: true,
        onReturnToLobby: () => returned = true,
      ),
    );

    expect(find.text('민수님 패배!'), findsOneWidget);
    expect(find.text('한 잔 마시기'), findsOneWidget);

    await tester.tap(find.text('대기실로'));
    expect(returned, isTrue);
  });

  testWidgets('guest sees a wait notice instead of the button', (tester) async {
    await pump(
      tester,
      GameResultPanel(
        loserName: '민수',
        isHost: false,
        onReturnToLobby: () {},
      ),
    );

    expect(find.text('대기실로'), findsNothing);
    expect(find.textContaining('방장이 대기실로 옮길 때까지'), findsOneWidget);
  });

  testWidgets('shows custom penalty text and detail', (tester) async {
    await pump(
      tester,
      GameResultPanel(
        loserName: '민수',
        isHost: false,
        onReturnToLobby: () {},
        penaltyText: '지목과 이름이 같았습니다. 한 잔 마시기',
        detail: '지목: 영희 / 이름: 영희',
      ),
    );

    expect(find.text('지목과 이름이 같았습니다. 한 잔 마시기'), findsOneWidget);
    expect(find.text('지목: 영희 / 이름: 영희'), findsOneWidget);
  });
}
