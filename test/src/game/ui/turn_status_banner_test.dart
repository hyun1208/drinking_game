import 'package:drinking_game/src/game/ui/turn_status_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget banner) {
    return tester.pumpWidget(MaterialApp(home: Scaffold(body: banner)));
  }

  testWidgets('my turn shows the headline, hint, and role', (tester) async {
    await pump(
      tester,
      const TurnStatusBanner(
        isMyTurn: true,
        roleLabel: '주최자',
        headline: '당신 차례',
        actionHint: '지목할 사람을 고르세요',
      ),
    );

    expect(find.text('주최자'), findsOneWidget);
    expect(find.text('당신 차례'), findsOneWidget);
    expect(find.text('지목할 사람을 고르세요'), findsOneWidget);
  });

  testWidgets('waiting turn names the current player', (tester) async {
    await pump(
      tester,
      const TurnStatusBanner(
        isMyTurn: false,
        headline: '민수님 차례',
        actionHint: '대기 중',
      ),
    );

    expect(find.text('민수님 차례'), findsOneWidget);
    expect(find.text('대기 중'), findsOneWidget);
  });

  testWidgets('my turn is emphasised with the primary container color', (tester) async {
    await pump(
      tester,
      const TurnStatusBanner(isMyTurn: true, headline: '당신 차례'),
    );
    final myTurnColor = tester.widget<Container>(find.byType(Container)).color;

    await pump(
      tester,
      const TurnStatusBanner(isMyTurn: false, headline: '민수님 차례'),
    );
    final waitingColor = tester.widget<Container>(find.byType(Container)).color;

    expect(myTurnColor, isNot(waitingColor));
  });

  testWidgets('omits optional rows when not provided', (tester) async {
    await pump(
      tester,
      const TurnStatusBanner(isMyTurn: false, headline: '관전 중'),
    );

    expect(find.text('관전 중'), findsOneWidget);
    expect(find.byType(Text), findsOneWidget);
  });
}
