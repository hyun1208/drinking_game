import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/game_providers.dart';
import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/game/round_settings_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _ThrowingGameRepository extends GameRepository {
  _ThrowingGameRepository({required super.firestore});

  @override
  Future<void> startGame({
    required String code,
    required int totalRounds,
    required int pickTimeLimitSec,
    required bool allowDuplicateMissions,
    List<String>? missionPool,
  }) {
    throw StateError('네트워크 오류가 발생했습니다.');
  }
}

void main() {
  Future<void> pumpSettings(
    WidgetTester tester, {
    required FakeFirebaseFirestore firestore,
    required String code,
    GameRepository? gameRepository,
  }) {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
          if (gameRepository != null) gameRepositoryProvider.overrideWithValue(gameRepository),
        ],
        child: MaterialApp(home: RoundSettingsScreen(code: code)),
      ),
    );
  }

  testWidgets('shows default values and starts the game with them', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    expect(find.text('1'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('totalRounds'), 1);
    expect(gameSnapshot.get('pickTimeLimitSec'), 20);
    expect(gameSnapshot.get('allowDuplicateMissions'), isTrue);
  });

  testWidgets('increasing the round count changes the value passed to startGame', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('totalRounds'), 2);
  });

  testWidgets('shows an error and clears the spinner when startGame throws', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final throwingRepository = _ThrowingGameRepository(firestore: firestore);

    await pumpSettings(
      tester,
      firestore: firestore,
      code: code,
      gameRepository: throwingRepository,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('네트워크 오류가 발생했습니다'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, '시작'), findsOneWidget);
  });
}
