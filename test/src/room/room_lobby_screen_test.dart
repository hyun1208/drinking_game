import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_lobby_screen.dart';
import 'package:drinking_game/src/room/room_repository.dart';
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

  testWidgets('ending the room (방 닫기) pops everyone back', (tester) async {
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

    await tester.tap(find.text('방 닫기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsNothing);
    expect(find.text('홈'), findsOneWidget);
  });
}
