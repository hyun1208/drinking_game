import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/game/round_history_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpHistory(
    WidgetTester tester, {
    required FakeFirebaseFirestore firestore,
    required String code,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [firestoreProvider.overrideWithValue(firestore)],
        child: MaterialApp(home: RoundHistoryScreen(code: code)),
      ),
    );
  }

  testWidgets('shows a message when there is no history yet', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpHistory(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    expect(find.text('아직 결과가 없습니다.'), findsOneWidget);
  });

  testWidgets('shows past round results grouped by round', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final gameRepository = GameRepository(firestore: firestore);
    await gameRepository.startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    await gameRepository.resolveRound(code);

    await pumpHistory(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    expect(find.text('라운드 1'), findsOneWidget);
    expect(find.text('방장'), findsOneWidget);
  });
}
