import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/home/home_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/create_room_screen.dart';
import 'package:drinking_game/src/room/join_room_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpHome(
    WidgetTester tester, {
    required FirebaseFirestore firestore,
    required MockFirebaseAuth firebaseAuth,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: HomeScreen()),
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

  testWidgets('tapping 방 만들기 opens the create room screen', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createHostProfile(firestore);

    await pumpHome(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.tap(find.text('방 만들기'));
    await tester.pumpAndSettle();

    expect(find.byType(CreateRoomScreen), findsOneWidget);
  });

  testWidgets('tapping 참가하기 opens the join room screen', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createHostProfile(firestore);

    await pumpHome(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.tap(find.text('참가하기'));
    await tester.pumpAndSettle();

    expect(find.byType(JoinRoomScreen), findsOneWidget);
  });
}
