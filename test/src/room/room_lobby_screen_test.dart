import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/card_draw_screen.dart';
import 'package:drinking_game/src/game/choseong_repository.dart';
import 'package:drinking_game/src/game/choseong_screen.dart';
import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/game/roulette_repository.dart';
import 'package:drinking_game/src/game/roulette_round.dart';
import 'package:drinking_game/src/game/roulette_screen.dart';
import 'package:drinking_game/src/game/round_history_screen.dart';
import 'package:drinking_game/src/game/game_category_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_lobby_screen.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:drinking_game/src/theme/app_theme.dart';
import 'package:drinking_game/src/theme/app_theme_id.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpLobby(
    WidgetTester tester, {
    required FirebaseFirestore firestore,
    required MockFirebaseAuth firebaseAuth,
    required String code,
    ThemeData? theme,
  }) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          theme: theme,
          home: const Scaffold(body: Text('홈')),
        ),
      ),
    );
    navigatorKey.currentState!.push(
      MaterialPageRoute(builder: (_) => RoomLobbyScreen(code: code)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('host sees the room name, participant list and a start-game button', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.text('금요일 파티'), findsOneWidget);
    expect(find.text('방장 · 게임 선택자'), findsOneWidget);
    expect(find.text('게임 시작'), findsOneWidget);
    expect(find.text('이전 결과 보기'), findsOneWidget);
  });

  testWidgets('every participant stays visible when the lobby uses the app theme', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest-1', nickname: '민수');
    await repository.joinRoom(code: code, uid: 'uid-guest-2', nickname: '영희');

    await pumpLobby(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      theme: buildAppTheme(themeId: AppThemeId.minimalClean, isDark: false),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('민수'), findsOneWidget);
    expect(find.text('영희'), findsOneWidget);
    expect(find.text('게임 시작'), findsOneWidget);
    expect(find.text('방 삭제'), findsOneWidget);
  });

  testWidgets('kicking a participant removes them from the list', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.text('참가자'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_remove));
    await tester.pumpAndSettle();

    expect(find.text('참가자'), findsNothing);
  });

  testWidgets('delegating game selection moves the 게임 선택자 badge', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    await tester.tap(find.byIcon(Icons.swap_horiz));
    await tester.pumpAndSettle();

    expect(find.textContaining('게임 선택자'), findsOneWidget);
    final snapshot = await firestore.collection('rooms').doc(code).get();
    expect(snapshot.get('gameSelectorUid'), 'uid-guest');
  });

  testWidgets('host can reclaim the game-selector role after delegating it away', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
    await repository.delegateGameSelector(code: code, gameSelectorUid: 'uid-guest');

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.byIcon(Icons.swap_horiz), findsOneWidget);

    await tester.tap(find.byIcon(Icons.swap_horiz));
    await tester.pumpAndSettle();

    final snapshot = await firestore.collection('rooms').doc(code).get();
    expect(snapshot.get('gameSelectorUid'), 'uid-host');
  });

  testWidgets('host can transfer host role to a participant after confirming', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    await tester.tap(find.byIcon(Icons.workspace_premium));
    await tester.pumpAndSettle();

    expect(find.text('참가자님에게 방장 권한을 넘기시겠어요?'), findsOneWidget);

    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    final snapshot = await firestore.collection('rooms').doc(code).get();
    expect(snapshot.get('hostUid'), 'uid-guest');
    expect(find.text('나가기'), findsOneWidget);
    expect(find.text('방 삭제'), findsNothing);
  });

  testWidgets('cancelling a host-transfer confirmation keeps the current host', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    await tester.tap(find.byIcon(Icons.workspace_premium));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();

    final snapshot = await firestore.collection('rooms').doc(code).get();
    expect(snapshot.get('hostUid'), 'uid-host');
    expect(find.text('방 삭제'), findsOneWidget);
  });

  testWidgets('non-host who gets kicked is popped back to the previous screen', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.byType(RoomLobbyScreen), findsOneWidget);

    await repository.removeParticipant(code: code, uid: 'uid-guest');
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsNothing);
    expect(find.text('홈'), findsOneWidget);
  });

  testWidgets('deleting the room (방 삭제) asks for confirmation, then deletes and pops everyone back',
      (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    await tester.tap(find.text('방 삭제'));
    await tester.pumpAndSettle();

    expect(find.text('정말 이 방을 삭제하시겠어요? 되돌릴 수 없습니다.'), findsOneWidget);
    expect(find.byType(RoomLobbyScreen), findsOneWidget);

    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsNothing);
    expect(find.text('홈'), findsOneWidget);
    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.exists, isFalse);
  });

  testWidgets('cancelling the 방 삭제 confirmation keeps the room', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    await tester.tap(find.text('방 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsOneWidget);
    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.exists, isTrue);
  });

  testWidgets('leaving (나가기) asks for confirmation before removing the participant', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    await tester.tap(find.text('나가기'));
    await tester.pumpAndSettle();

    expect(find.text('정말 나가시겠어요?'), findsOneWidget);
    expect(find.byType(RoomLobbyScreen), findsOneWidget);

    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsNothing);
    expect(find.text('홈'), findsOneWidget);
  });

  testWidgets('the lobby AppBar has no back button', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('Back'), findsNothing);
  });

  testWidgets('게임 시작 button is gated on gameSelectorUid, not hostUid', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
    await repository.delegateGameSelector(code: code, gameSelectorUid: 'uid-guest');

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.text('게임 시작'), findsOneWidget);
  });

  testWidgets('tapping 게임 시작 opens the game category screen', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);
    await tester.tap(find.text('게임 시작'));
    await tester.pumpAndSettle();

    expect(find.byType(GameCategoryScreen), findsOneWidget);
  });

  testWidgets('tapping 이전 결과 보기 opens the history screen', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);
    await tester.tap(find.text('이전 결과 보기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoundHistoryScreen), findsOneWidget);
  });

  testWidgets('playing status shows the real CardDrawScreen instead of a placeholder',
      (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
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

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.byType(CardDrawScreen), findsOneWidget);
  });

  testWidgets('playing status with roulette selectedGameType shows RouletteScreen',
      (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await RouletteRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      mode: RouletteMode.personOnly,
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.byType(RouletteScreen), findsOneWidget);
  });

  testWidgets('playing status with choseong selectedGameType shows ChoseongScreen',
      (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await ChoseongRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 20,
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.byType(ChoseongScreen), findsOneWidget);
  });

  testWidgets('heartbeat timer refreshes lastSeenAt and prunes stale participants', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
    final guestRef = firestore
        .collection('rooms')
        .doc(code)
        .collection('participants')
        .doc('uid-guest');
    await guestRef.update({
      'lastSeenAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(minutes: 11))),
    });
    final hostRef = firestore
        .collection('rooms')
        .doc(code)
        .collection('participants')
        .doc('uid-host');
    await hostRef.update({
      'lastSeenAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(seconds: 25))),
    });

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();

    final hostSnapshot = await hostRef.get();
    final hostLastSeenAt = (hostSnapshot.get('lastSeenAt') as Timestamp).toDate();
    expect(DateTime.now().difference(hostLastSeenAt), lessThan(const Duration(seconds: 5)));
    expect((await guestRef.get()).exists, isFalse);
  });
}
