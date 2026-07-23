import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('currentUserProfileProvider emits null when signed out', () async {
    final mockFirebaseAuth = MockFirebaseAuth();
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
        firestoreProvider.overrideWithValue(firestore),
      ],
    );
    addTearDown(container.dispose);

    // Keep the StreamProvider alive across the async gap (see note in
    // Task 4's test) so the .future read below actually resolves.
    final subscription = container.listen(currentUserProfileProvider, (_, __) {});
    addTearDown(subscription.close);

    final profile = await container.read(currentUserProfileProvider.future);

    expect(profile, isNull);
  });

  test('currentUserProfileProvider emits the profile for the signed-in user', () async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
        firestoreProvider.overrideWithValue(firestore),
      ],
    );
    addTearDown(container.dispose);

    final subscription = container.listen(currentUserProfileProvider, (_, __) {});
    addTearDown(subscription.close);

    final profile = await container.read(currentUserProfileProvider.future);

    expect(profile?.nickname, 'Tester');
  });
}
