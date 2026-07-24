import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/join_room_screen.dart';
import 'package:drinking_game/src/room/room_lobby_screen.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpJoinScreen(
    WidgetTester tester, {
    required FirebaseFirestore firestore,
    required MockFirebaseAuth firebaseAuth,
    String? initialCode,
    String? initialRoomName,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(
          home: JoinRoomScreen(initialCode: initialCode, initialRoomName: initialRoomName),
        ),
      ),
    );
  }

  Future<void> createGuestProfile(FirebaseFirestore firestore) {
    return firestore.collection('users').doc('uid-guest').set({
      'nickname': 'Guest',
      'googleDisplayName': 'Guest',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  testWidgets('joining a valid code navigates to the room lobby', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createGuestProfile(firestore);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpJoinScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '방 코드'), code);
    await tester.tap(find.text('참가하기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsOneWidget);
  });

  testWidgets('joining a password-protected room with the correct password succeeds', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createGuestProfile(firestore);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
      password: '1234',
    );

    await pumpJoinScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '방 코드'), code);
    await tester.enterText(find.widgetWithText(TextField, '비밀번호 (해당하는 경우)'), '1234');
    await tester.tap(find.text('참가하기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsOneWidget);
  });

  testWidgets('shows an error for a wrong password', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createGuestProfile(firestore);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
      password: '1234',
    );

    await pumpJoinScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '방 코드'), code);
    await tester.enterText(find.widgetWithText(TextField, '비밀번호 (해당하는 경우)'), '0000');
    await tester.tap(find.text('참가하기'));
    await tester.pumpAndSettle();

    expect(find.textContaining('비밀번호가 올바르지 않습니다'), findsOneWidget);
    expect(find.byType(RoomLobbyScreen), findsNothing);
  });

  testWidgets('pre-fills the room code when initialCode is provided', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createGuestProfile(firestore);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpJoinScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth, initialCode: code);
    await tester.pumpAndSettle();

    expect(find.text(code), findsOneWidget);

    await tester.tap(find.text('참가하기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsOneWidget);
  });

  testWidgets('shows the room name when initialRoomName is provided', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createGuestProfile(firestore);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpJoinScreen(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      initialCode: code,
      initialRoomName: '금요일 파티',
    );
    await tester.pumpAndSettle();

    expect(find.text('선택한 방: 금요일 파티'), findsOneWidget);
    expect(find.text(code), findsOneWidget);
  });

  testWidgets('shows an error for an unknown code', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createGuestProfile(firestore);

    await pumpJoinScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '방 코드'), '999999');
    await tester.tap(find.text('참가하기'));
    await tester.pumpAndSettle();

    expect(find.textContaining('찾을 수 없습니다'), findsOneWidget);
  });
}
