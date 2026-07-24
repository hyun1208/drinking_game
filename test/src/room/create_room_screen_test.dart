import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/create_room_screen.dart';
import 'package:drinking_game/src/room/room_lobby_screen.dart';
import 'package:drinking_game/src/room/room_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _ThrowingRoomRepository extends RoomRepository {
  _ThrowingRoomRepository({required super.firestore});

  @override
  Future<String> createRoom({
    required String hostUid,
    required String hostNickname,
    required String roomName,
    String? password,
  }) {
    throw StateError('방 코드 생성에 실패했습니다. 다시 시도해주세요.');
  }
}

void main() {
  Future<void> pumpCreateScreen(
    WidgetTester tester, {
    required FirebaseFirestore firestore,
    required MockFirebaseAuth firebaseAuth,
    RoomRepository? roomRepository,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
          if (roomRepository != null) roomRepositoryProvider.overrideWithValue(roomRepository),
        ],
        child: const MaterialApp(home: CreateRoomScreen()),
      ),
    );
  }

  Future<void> createHostProfile(FirebaseFirestore firestore) {
    return firestore.collection('users').doc('uid-host').set({
      'nickname': 'Host',
      'googleDisplayName': 'Host',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  testWidgets('creating a room with a name navigates to the lobby', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createHostProfile(firestore);

    await pumpCreateScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '방 이름'), '금요일 파티');
    await tester.tap(find.text('만들기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsOneWidget);
  });

  testWidgets('shows an error when the room name is empty', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createHostProfile(firestore);

    await pumpCreateScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.tap(find.text('만들기'));
    await tester.pumpAndSettle();

    expect(find.text('방 이름을 입력해주세요.'), findsOneWidget);
    expect(find.byType(RoomLobbyScreen), findsNothing);
  });

  testWidgets('shows an error and clears the spinner when createRoom throws', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createHostProfile(firestore);
    final throwingRepository = _ThrowingRoomRepository(firestore: firestore);

    await pumpCreateScreen(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      roomRepository: throwingRepository,
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '방 이름'), '금요일 파티');
    await tester.tap(find.text('만들기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('방 코드 생성에 실패했습니다'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, '만들기'), findsOneWidget);
  });
}
