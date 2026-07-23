import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/auth/auth_repository.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('authStateChangesProvider emits the current user from the repository', () async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);

    final container = ProviderContainer(
      overrides: [firebaseAuthProvider.overrideWithValue(mockFirebaseAuth)],
    );
    addTearDown(container.dispose);

    // Riverpod does not guarantee a StreamProvider stays subscribed across
    // an async gap unless something is listening to it; container.listen
    // keeps it alive so the .future read below actually resolves.
    final subscription = container.listen(authStateChangesProvider, (_, __) {});
    addTearDown(subscription.close);

    final user = await container.read(authStateChangesProvider.future);

    expect(user?.uid, 'uid-1');
  });

  test('authRepositoryProvider builds a repository backed by the overridden auth instance', () {
    final mockFirebaseAuth = MockFirebaseAuth();
    final container = ProviderContainer(
      overrides: [firebaseAuthProvider.overrideWithValue(mockFirebaseAuth)],
    );
    addTearDown(container.dispose);

    final repository = container.read(authRepositoryProvider);

    expect(repository, isA<AuthRepository>());
    expect(repository.currentUser, isNull);
  });
}
