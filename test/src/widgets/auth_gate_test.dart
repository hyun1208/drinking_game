import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/auth/nickname_entry_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/profile/profile_repository.dart';
import 'package:drinking_game/src/profile/user_profile.dart';
import 'package:drinking_game/src/theme/app_theme_id.dart';
import 'package:drinking_game/src/widgets/auth_gate.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _ThrowingProfileRepository implements ProfileRepository {
  int createAttempts = 0;

  @override
  Future<void> createProfileIfNotExists({
    required String uid,
    required String nickname,
    String? googleDisplayName,
    String? photoUrl,
  }) async {
    createAttempts++;
    throw Exception('profile create failed');
  }

  @override
  Stream<UserProfile?> watchProfile(String uid) => Stream.value(null);

  @override
  Future<void> updateNickname({required String uid, required String nickname}) async {}

  @override
  Future<void> updateTheme({
    required String uid,
    required AppThemeId themeId,
    required bool isDarkMode,
  }) async {}
}

void main() {
  testWidgets('shows NicknameEntryScreen when signed out', (tester) async {
    final mockFirebaseAuth = MockFirebaseAuth();
    final firestore = FakeFirebaseFirestore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: AuthGate()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NicknameEntryScreen), findsOneWidget);
    expect(find.text('시작하기'), findsOneWidget);
    expect(find.text('Google로 계속'), findsOneWidget);
  });

  testWidgets('shows HomeScreen and creates a profile when signed in', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: AuthGate()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('오늘 한잔'), findsOneWidget);
    final snapshot = await firestore.collection('users').doc('uid-1').get();
    expect(snapshot.exists, isTrue);
    expect(snapshot.get('nickname'), 'Tester');
  });

  testWidgets('anonymous sign-in uses pending nickname for profile', (tester) async {
    final mockFirebaseAuth = MockFirebaseAuth();
    final firestore = FakeFirebaseFirestore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: AuthGate()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '술고래');
    await tester.tap(find.text('시작하기'));
    await tester.pumpAndSettle();

    expect(find.textContaining('술고래님, 오늘 한잔'), findsOneWidget);
    final snapshot = await firestore.collection('users').doc(mockFirebaseAuth.currentUser!.uid).get();
    expect(snapshot.get('nickname'), '술고래');
    expect(snapshot.get('googleDisplayName'), isNull);
  });

  testWidgets('shows an error with retry when profile creation fails', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final throwingRepository = _ThrowingProfileRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          profileRepositoryProvider.overrideWithValue(throwingRepository),
        ],
        child: const MaterialApp(home: AuthGate()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('프로필 생성'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);
    expect(find.textContaining('오늘 한잔'), findsNothing);
    expect(throwingRepository.createAttempts, 1);

    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();

    expect(throwingRepository.createAttempts, 2);
    expect(find.textContaining('프로필 생성'), findsOneWidget);
  });
}
