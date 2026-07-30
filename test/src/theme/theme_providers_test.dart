import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/theme/theme_providers.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// activeThemeDataProvider calls buildAppTheme() for real, which uses
// google_fonts. flutter_test replaces the global HttpOverrides with one
// that makes every real HTTP request return a fake 400 response (see
// packages/flutter_test/lib/src/_binding_io.dart), so google_fonts can
// never actually download font bytes while running under `flutter test`.
// When that download "fails" (asynchronously, after buildAppTheme has
// already returned a ThemeData built from fallback fonts), google_fonts
// lets an internal, unlistened continuation future reject, which
// flutter_test reports as an uncaught async error unrelated to the
// test's real assertions.
//
// We only need to shield the *synchronous* provider read that triggers
// the font load -- not the surrounding test body -- so this helper wraps
// just that call in a zone that silently absorbs the leak. Because the
// wrapped call is synchronous end-to-end, if `read` itself throws for a
// genuine reason, `value` below is never assigned and accessing it
// throws a normal (unguarded) LateInitializationError, so a real failure
// still surfaces; `expect(...)` in the caller always runs completely
// outside this zone, so genuine assertion failures are never at risk of
// being swallowed or of hanging (see test/src/theme/app_theme_test.dart
// for the sibling pattern used for Task 1's tests, which guards whole
// synchronous test bodies instead -- wrapping this file's second, async
// test body the same way was tried and found to make a real failure
// hang for the full 30s test timeout instead of failing fast, because
// the zone's uncaught-error interception leaves the awaited continuation
// future permanently unresolved; narrowing the guard to just this
// synchronous read avoids that hazard entirely).
T _readIgnoringFontLoadLeak<T>(T Function() read) {
  late T value;
  runZonedGuarded(() {
    value = read();
  }, (error, stack) {
    // Ignore: the benign google_fonts leak described above.
  });
  return value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('defaults to neonParty dark when there is no signed-in profile', () {
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(MockFirebaseAuth()),
        firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
      ],
    );
    addTearDown(container.dispose);

    final theme = _readIgnoringFontLoadLeak(() => container.read(activeThemeDataProvider));

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF1A1612));
  });

  test('uses the signed-in user\'s saved theme once the profile loads', () async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': '테스터',
      'googleDisplayName': '테스터',
      'photoUrl': null,
      'createdAt': Timestamp.now(),
      'themeId': 'minimalClean',
      'isDarkMode': false,
    });
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(
          MockFirebaseAuth(mockUser: MockUser(uid: 'uid-1'), signedIn: true),
        ),
        firestoreProvider.overrideWithValue(firestore),
      ],
    );
    addTearDown(container.dispose);

    // Keep the StreamProvider alive across the async gap (see the same
    // note in test/src/profile/profile_providers_test.dart) so the
    // .future read below actually resolves instead of hanging.
    final subscription = container.listen(currentUserProfileProvider, (_, __) {});
    addTearDown(subscription.close);

    await container.read(currentUserProfileProvider.future);

    final theme = _readIgnoringFontLoadLeak(() => container.read(activeThemeDataProvider));

    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, const Color(0xFFFFF7E8));
  });
}
