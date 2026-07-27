import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/card_draw_screen.dart';
import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpCardDraw(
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
        child: MaterialApp(home: CardDrawScreen(code: code, isHost: isHost)),
      ),
    );
    // FakeFirebaseFirestore's document/query snapshots() streams deliver
    // their first value via chained microtasks (rxdart startWith /
    // get().then), never synchronously within the initial pumpWidget
    // frame. A couple of zero-duration pumps let those chained
    // microtasks resolve and rebuild the tree with the loaded data.
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }
  }

  Finder findUnpickedCardEmoji() => find.byWidgetPredicate(
        (widget) => widget is Text && const {'🍺', '🎲', '🃏', '🥂'}.contains(widget.data),
      );

  Future<void> expireRoundNow(FakeFirebaseFirestore firestore, String code) {
    return firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .update({'roundEndsAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(seconds: 1)))});
  }

  testWidgets('picking phase shows one card per participant', (tester) async {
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
    await GameRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);

    expect(findUnpickedCardEmoji(), findsNWidgets(2));
  });

  testWidgets('tapping an unpicked card marks it picked', (tester) async {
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
    await GameRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);
    await tester.tap(findUnpickedCardEmoji());
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.lock), findsOneWidget);
  });

  testWidgets('tapping an already-picked card shows a snackbar', (tester) async {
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
    final gameRepository = GameRepository(firestore: firestore);
    await gameRepository.startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    final cardsSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .collection('cards')
        .get();
    await gameRepository.pickCard(code: code, cardId: cardsSnapshot.docs.first.id, uid: 'uid-guest');

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);
    await tester.tap(find.byIcon(Icons.lock));
    await tester.pump();

    expect(find.text('이미 선택된 카드입니다'), findsOneWidget);
  });

  testWidgets('tapping a second card after already picking one shows a snackbar', (tester) async {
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
    final gameRepository = GameRepository(firestore: firestore);
    await gameRepository.startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    final cardsSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .collection('cards')
        .get();
    await gameRepository.pickCard(code: code, cardId: cardsSnapshot.docs.first.id, uid: 'uid-host');

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);
    await tester.tap(findUnpickedCardEmoji());
    await tester.pump();

    expect(find.text('이미 카드를 선택하셨습니다'), findsOneWidget);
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
    await GameRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    await expireRoundNow(firestore, code);

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);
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

  testWidgets('non-host client resolves the round after the grace period if the host has not',
      (tester) async {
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
    await GameRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    // Already 9 seconds past expiry -> already past the 8-second host grace period.
    await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .update({
      'roundEndsAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(seconds: 9))),
    });

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: false);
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

  testWidgets('revealed phase shows results and lets the game selector return to the lobby',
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
    final gameRepository = GameRepository(firestore: firestore);
    await gameRepository.startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    await gameRepository.resolveRound(code);

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);
    await tester.pumpAndSettle();

    expect(find.text('방장'), findsOneWidget);
    expect(find.text('🍺'), findsOneWidget);
    expect(find.text('대기실로 돌아가기'), findsOneWidget);

    await tester.tap(find.text('대기실로 돌아가기'));
    await tester.pumpAndSettle();

    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('status'), 'waiting');
  });

  testWidgets(
      'reveals shortly after every participant has picked, even with plenty of time remaining',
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
    final gameRepository = GameRepository(firestore: firestore);
    await gameRepository.startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 30,
      allowDuplicateMissions: true,
    );
    final cardsSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .collection('cards')
        .get();
    await gameRepository.pickCard(code: code, cardId: cardsSnapshot.docs.first.id, uid: 'uid-host');

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);

    expect(find.text('모두 선택했습니다! 2초 후 결과를 공개합니다...'), findsOneWidget);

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

  testWidgets('unpicked cards show a distinct emoji per card design', (tester) async {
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
    await GameRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);

    expect(find.text('🍺'), findsOneWidget);
    expect(find.text('🎲'), findsOneWidget);
  });
}
