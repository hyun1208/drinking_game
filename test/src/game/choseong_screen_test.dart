import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/choseong_repository.dart';
import 'package:drinking_game/src/game/choseong_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpChoseong(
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
        child: MaterialApp(home: ChoseongScreen(code: code, isHost: isHost)),
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }
  }

  Future<void> expireRoundNow(FakeFirebaseFirestore firestore, String code) {
    return firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .update({
      'roundEndsAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(seconds: 1))),
    });
  }

  testWidgets('guessing phase shows the choseong of the word and a guess input', (tester) async {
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
    await ChoseongRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 20,
      wordPool: ['사과'],
    );

    await pumpChoseong(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );

    expect(find.text('ㅅㄱ'), findsOneWidget);
    expect(find.widgetWithText(TextField, '정답 입력'), findsOneWidget);
  });

  testWidgets(
      'submitting the correct guess shows a checkmark and hides the input for that participant',
      (tester) async {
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
    await ChoseongRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 20,
      wordPool: ['사과'],
    );

    await pumpChoseong(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.enterText(find.widgetWithText(TextField, '정답 입력'), '사과');
    await tester.tap(find.text('제출'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text('정답을 맞혔습니다! 다른 사람을 기다려주세요.'), findsOneWidget);
    expect(find.widgetWithText(TextField, '정답 입력'), findsNothing);
  });

  testWidgets('submitting a wrong guess shows a snackbar and keeps the input available',
      (tester) async {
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
    await ChoseongRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 20,
      wordPool: ['사과'],
    );

    await pumpChoseong(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.enterText(find.widgetWithText(TextField, '정답 입력'), '바나나');
    await tester.tap(find.text('제출'));
    await tester.pump();

    expect(find.text('오답입니다'), findsOneWidget);
    expect(find.widgetWithText(TextField, '정답 입력'), findsOneWidget);
  });

  testWidgets('host client auto-resolves the round once it has already expired', (tester) async {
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
    await ChoseongRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 20,
      wordPool: ['사과'],
    );
    await expireRoundNow(firestore, code);

    await pumpChoseong(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('phase'), 'revealed');
    expect(find.textContaining('결과'), findsOneWidget);
  });

  testWidgets(
      'revealed phase shows the answer and results, and lets the game selector return to the lobby',
      (tester) async {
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
    final repository = ChoseongRepository(firestore: firestore);
    await repository.startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 20,
      wordPool: ['사과'],
    );
    await repository.resolveRound(code);

    await pumpChoseong(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.pumpAndSettle();

    expect(find.text('정답: 사과'), findsOneWidget);
    expect(find.text('방장'), findsOneWidget);
    expect(find.text('대기실로 돌아가기'), findsOneWidget);

    await tester.tap(find.text('대기실로 돌아가기'));
    await tester.pumpAndSettle();

    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('status'), 'waiting');
  });

  testWidgets(
      'reveals shortly after every participant has solved it, even with plenty of time remaining',
      (tester) async {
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
    final repository = ChoseongRepository(firestore: firestore);
    await repository.startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 30,
      wordPool: ['사과'],
    );

    await pumpChoseong(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.enterText(find.widgetWithText(TextField, '정답 입력'), '사과');
    await tester.tap(find.text('제출'));
    await tester.pumpAndSettle();

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('phase'), 'revealed');
  });
}
