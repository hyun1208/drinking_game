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
// assertions. Run the body inside a guarded zone to absorb that expected,
// benign leak -- but capture any *real* TestFailure the body throws
// synchronously and rethrow it after the zone call returns, so a genuinely
// broken assertion still fails the test (runZonedGuarded on its own would
// silently swallow a synchronous throw from body, including TestFailure).
// See test/src/theme/theme_providers_test.dart's _readIgnoringFontLoadLeak
// for the narrower variant needed for an *async* test -- wrapping a whole
// async body this same way was tried there and found to hang for the full
// test timeout on a real failure instead of failing fast.
void _guardedTest(String description, void Function() body) {
  test(description, () {
    Object? capturedFailure;
    runZonedGuarded(body, (error, stack) {
      if (error is TestFailure) {
        capturedFailure = error;
        return;
      }
      // Anything else here is the known benign google_fonts leak -- ignore.
    });
    if (capturedFailure != null) {
      // ignore: only_throw_errors
      throw capturedFailure!;
    }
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

  _guardedTest('button text (labelLarge) also uses Gaegu, not the body font', () {
    final theme = buildAppTheme(themeId: AppThemeId.neonParty, isDark: true);

    expect(theme.textTheme.labelLarge?.fontFamily, isNotNull);
    expect(theme.textTheme.bodyLarge?.fontFamily, isNotNull);
    expect(
      theme.textTheme.labelLarge?.fontFamily,
      isNot(equals(theme.textTheme.bodyLarge?.fontFamily)),
    );
  });

  _guardedTest(
      'elevated buttons use the primary color for guaranteed contrast, not the auto-derived surface color',
      () {
    for (final themeId in AppThemeId.values) {
      for (final isDark in [true, false]) {
        final theme = buildAppTheme(themeId: themeId, isDark: isDark);
        final style = theme.elevatedButtonTheme.style;
        final reason = 'themeId=$themeId isDark=$isDark';

        expect(style, isNotNull, reason: reason);
        expect(
          style!.backgroundColor?.resolve(<WidgetState>{}),
          theme.colorScheme.primary,
          reason: reason,
        );
        expect(
          style.foregroundColor?.resolve(<WidgetState>{}),
          theme.colorScheme.onPrimary,
          reason: reason,
        );
      }
    }
  });
}
