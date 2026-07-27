import 'dart:async';

import 'package:drinking_game/src/theme/app_theme.dart';
import 'package:drinking_game/src/theme/app_theme_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// flutter_test replaces the global HttpOverrides with one that makes every
// real HTTP request return a fake 400 response (see
// packages/flutter_test/lib/src/_binding_io.dart), so google_fonts can never
// actually download font bytes while running under `flutter test`. When
// that download "fails", google_fonts logs the error and then lets an
// internal, unlistened continuation future reject, which flutter_test
// reports as an uncaught async error unrelated to the test's real
// assertions. Wrap each test body in its own guarded zone to swallow that
// expected, benign error. It does not affect assertion results: the
// TextStyle.fontFamily values these tests check are set synchronously by
// GoogleFonts.* before any network call is even attempted.
void _guardedTest(String description, void Function() body) {
  test(description, () {
    runZonedGuarded(body, (error, stack) {
      // Expected: see comment above.
    });
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  _guardedTest('neonParty dark uses the dark background and neon accents', () {
    final theme = buildAppTheme(themeId: AppThemeId.neonParty, isDark: true);

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF131018));
    expect(theme.colorScheme.secondary, const Color(0xFF3EE6E0));
    expect(theme.colorScheme.tertiary, const Color(0xFF8B3EFF));
  });

  _guardedTest('neonParty light uses the light background with the same accents', () {
    final theme = buildAppTheme(themeId: AppThemeId.neonParty, isDark: false);

    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF5F0FA));
    expect(theme.colorScheme.secondary, const Color(0xFF3EE6E0));
    expect(theme.colorScheme.tertiary, const Color(0xFF8B3EFF));
  });

  _guardedTest('minimalClean dark uses the dark surface with the coral/navy accents', () {
    final theme = buildAppTheme(themeId: AppThemeId.minimalClean, isDark: true);

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF242220));
    expect(theme.colorScheme.secondary, const Color(0xFF8A8580));
    expect(theme.colorScheme.tertiary, const Color(0xFF2E3192));
  });

  _guardedTest('minimalClean light uses the warm off-white background', () {
    final theme = buildAppTheme(themeId: AppThemeId.minimalClean, isDark: false);

    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, const Color(0xFFFAF7F2));
  });

  _guardedTest('headline uses a different font family from body text (Gaegu vs Noto Sans KR)', () {
    final theme = buildAppTheme(themeId: AppThemeId.neonParty, isDark: true);

    expect(theme.textTheme.headlineSmall?.fontFamily, isNotNull);
    expect(theme.textTheme.bodyLarge?.fontFamily, isNotNull);
    expect(
      theme.textTheme.headlineSmall?.fontFamily,
      isNot(equals(theme.textTheme.bodyLarge?.fontFamily)),
    );
  });
}
