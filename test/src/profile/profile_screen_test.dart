import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/profile/profile_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the current nickname and allows editing it', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('닉네임: Tester'), findsOneWidget);

    await tester.tap(find.text('닉네임 변경'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '새닉네임');
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    expect(find.text('닉네임: 새닉네임'), findsOneWidget);
  });

  testWidgets('signing out clears the current user', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();

    expect(mockFirebaseAuth.currentUser, isNull);
  });

  testWidgets('signing out pops back to the underlying route', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    );
                  },
                  child: const Text('base route'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('base route'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);

    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();

    expect(find.byType(ProfileScreen), findsNothing);
    expect(find.text('base route'), findsOneWidget);
  });

  testWidgets('shows theme chips and highlights the current selection', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
      'themeId': 'minimalClean',
      'isDarkMode': false,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final minimalChip = tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '미니멀 클린'));
    expect(minimalChip.selected, isTrue);
    final neonChip = tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '네온 파티'));
    expect(neonChip.selected, isFalse);
  });

  testWidgets('tapping a theme chip updates the saved theme', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
      'themeId': 'neonParty',
      'isDarkMode': true,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, '미니멀 클린'));
    await tester.pumpAndSettle();

    final snapshot = await firestore.collection('users').doc('uid-1').get();
    expect(snapshot.get('themeId'), 'minimalClean');
  });

  testWidgets('toggling the dark mode switch updates the saved preference', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
      'themeId': 'neonParty',
      'isDarkMode': true,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    final snapshot = await firestore.collection('users').doc('uid-1').get();
    expect(snapshot.get('isDarkMode'), isFalse);
  });
}
