import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/roulette_repository.dart';
import 'package:drinking_game/src/game/roulette_round.dart';
import 'package:drinking_game/src/game/roulette_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpRoulette(
    WidgetTester tester, {
    required FakeFirebaseFirestore firestore,
    required MockFirebaseAuth firebaseAuth,
    required String code,
    required bool isHost,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: RouletteScreen(code: code, isHost: isHost)),
      ),
    );
    // fake_cloud_firestore delivers a stream's first value via chained
    // microtasks -- a few zero-duration pumps let those resolve before we
    // assert on the built tree. Increase this if the RED run shows the
    // first assertion still seeing stale/loading state.
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }
  }

  testWidgets('idle phase shows 돌리기 only for the game selector', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await RouletteRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      mode: RouletteMode.personOnly,
    );

    await pumpRoulette(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );

    expect(find.text('돌리기'), findsOneWidget);
    expect(find.text('🎯'), findsOneWidget);
  });

  testWidgets('idle phase shows waiting text for a non-selector', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-guest', displayName: 'Guest'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final roomRepository = RoomRepository(firestore: firestore);
    final code = await roomRepository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
    await RouletteRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      mode: RouletteMode.personOnly,
    );

    await pumpRoulette(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: false,
    );

    expect(find.text('돌리기'), findsNothing);
    expect(find.text('게임선택자가 돌리기를 누르면 시작됩니다.'), findsOneWidget);
  });

  testWidgets('tapping 돌리기 shows suspense text, then reveals the result', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await RouletteRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      mode: RouletteMode.personOnly,
    );

    await pumpRoulette(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );

    await tester.tap(find.text('돌리기'));
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }

    expect(find.text('두구두구두구...'), findsOneWidget);
    expect(find.text('🎲'), findsOneWidget);
    expect(find.textContaining('당첨:'), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('당첨: 방장'), findsOneWidget);
    expect(find.text('🎉'), findsOneWidget);
  });

  testWidgets('revealed phase shows 다음 라운드 when more rounds remain', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final repository = RouletteRepository(firestore: firestore);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.startGame(code: code, totalRounds: 2, mode: RouletteMode.personOnly);
    await repository.spin(code);

    await pumpRoulette(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('다음 라운드'), findsOneWidget);

    await tester.tap(find.text('다음 라운드'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('roundIndex'), 2);
    expect(gameSnapshot.get('phase'), 'idle');
  });

  testWidgets('revealed phase shows 대기실로 돌아가기 on the last round', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final repository = RouletteRepository(firestore: firestore);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.startGame(code: code, totalRounds: 1, mode: RouletteMode.personOnly);
    await repository.spin(code);

    await pumpRoulette(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('대기실로 돌아가기'), findsOneWidget);

    await tester.tap(find.text('대기실로 돌아가기'));
    await tester.pumpAndSettle();

    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('status'), 'waiting');
  });

  testWidgets('suspense phase shows a spinning name that settles on the actual winner',
      (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final roomRepository = RoomRepository(firestore: firestore);
    final code = await roomRepository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
    await RouletteRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      mode: RouletteMode.personOnly,
    );

    await pumpRoulette(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );

    await tester.tap(find.text('돌리기'));
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }

    final showingHost = find.text('방장').evaluate().isNotEmpty;
    final showingGuest = find.text('참가자').evaluate().isNotEmpty;
    expect(showingHost || showingGuest, isTrue);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    final winnerNickname = gameSnapshot.get('resultNickname') as String;

    expect(find.text('당첨: $winnerNickname'), findsOneWidget);
  });
}
