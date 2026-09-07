import 'package:drinking_game/src/auth/auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthRepository', () {
    test('authStateChanges relays the underlying FirebaseAuth stream', () async {
      final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
      final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
      final repository = AuthRepository(firebaseAuth: mockFirebaseAuth);

      final firstEvent = await repository.authStateChanges().first;

      expect(firstEvent?.uid, 'uid-1');
    });

    test('currentUser returns the signed-in user', () {
      final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
      final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
      final repository = AuthRepository(firebaseAuth: mockFirebaseAuth);

      expect(repository.currentUser?.uid, 'uid-1');
    });

    test('signOut clears the current user', () async {
      final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
      final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
      final repository = AuthRepository(firebaseAuth: mockFirebaseAuth);

      await repository.signOut();

      expect(repository.currentUser, isNull);
    });

    test('signInWithGoogle on non-web uses mobileGoogleSignIn when provided', () async {
      final mockUser = MockUser(uid: 'uid-mobile', displayName: 'Mobile');
      final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser);
      var called = false;
      final repository = AuthRepository(
        firebaseAuth: mockFirebaseAuth,
        mobileGoogleSignIn: (auth) async {
          called = true;
          return auth.signInWithCredential(
            GoogleAuthProvider.credential(idToken: 'test-id-token'),
          );
        },
      );

      final credential = await repository.signInWithGoogle();

      expect(called, isTrue);
      expect(credential.user?.uid, 'uid-mobile');
    });

    test('signInAnonymously signs in an anonymous user', () async {
      final mockFirebaseAuth = MockFirebaseAuth();
      final repository = AuthRepository(firebaseAuth: mockFirebaseAuth);

      final credential = await repository.signInAnonymously();

      expect(credential.user?.isAnonymous, isTrue);
      expect(repository.currentUser?.isAnonymous, isTrue);
    });

    test('linkWithGoogle throws when there is no current user', () async {
      final repository = AuthRepository(firebaseAuth: MockFirebaseAuth());

      expect(
        () => repository.linkWithGoogle(),
        throwsA(isA<StateError>()),
      );
    });

    test('linkWithGoogle throws when the user is not anonymous', () async {
      final mockUser = MockUser(uid: 'uid-1', displayName: 'G', isAnonymous: false);
      final repository = AuthRepository(
        firebaseAuth: MockFirebaseAuth(mockUser: mockUser, signedIn: true),
        googleCredentialFactory: () async =>
            GoogleAuthProvider.credential(idToken: 'link-id-token'),
      );

      expect(
        () => repository.linkWithGoogle(),
        throwsA(isA<StateError>()),
      );
    });
  });
}
