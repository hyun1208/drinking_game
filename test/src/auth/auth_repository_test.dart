import 'package:drinking_game/src/auth/auth_repository.dart';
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

    test('signInWithGoogle throws UnsupportedError outside the web platform', () {
      final mockFirebaseAuth = MockFirebaseAuth();
      final repository = AuthRepository(firebaseAuth: mockFirebaseAuth);

      expect(repository.signInWithGoogle(), throwsA(isA<UnsupportedError>()));
    });
  });
}
