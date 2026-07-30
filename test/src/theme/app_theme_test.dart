import 'dart:async';

import 'package:drinking_game/src/theme/app_theme.dart';
import 'package:drinking_game/src/theme/app_theme_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void _guardedTest(String description, void Function() body) {
  test(description, () {
    Object? capturedFailure;
    runZonedGuarded(body, (error, stack) {
      if (error is TestFailure) {
        capturedFailure = error;
        return;
      }
    });
    if (capturedFailure != null) {
      // ignore: only_throw_errors
      throw capturedFailure!;
    }
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  _guardedTest('neonParty dark uses the dark card-table background', () {
    final theme = buildAppTheme(themeId: AppThemeId.neonParty, isDark: true);

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF1A1612));
    expect(theme.colorScheme.primary, kStampRed);
    expect(theme.colorScheme.secondary, kRuleTeal);
    expect(theme.colorScheme.tertiary, kSuiteNavy);
  });

  _guardedTest('neonParty light uses the warm parchment background', () {
    final theme = buildAppTheme(themeId: AppThemeId.neonParty, isDark: false);

    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF3E8D6));
    expect(theme.colorScheme.secondary, kRuleTeal);
  });

  _guardedTest('minimalClean dark uses the dark paper surface', () {
    final theme = buildAppTheme(themeId: AppThemeId.minimalClean, isDark: true);

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF2A241C));
    expect(theme.colorScheme.secondary, kRuleTeal);
    expect(theme.colorScheme.tertiary, kSuiteNavy);
  });

  _guardedTest('minimalClean light uses the party-card paper background', () {
    final theme = buildAppTheme(themeId: AppThemeId.minimalClean, isDark: false);

    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, kPaper);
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

  _guardedTest('button themes never force an infinite minimum width', () {
    for (final themeId in AppThemeId.values) {
      for (final isDark in [true, false]) {
        final theme = buildAppTheme(themeId: themeId, isDark: isDark);
        final reason = 'themeId=$themeId isDark=$isDark';

        for (final style in [
          theme.elevatedButtonTheme.style,
          theme.outlinedButtonTheme.style,
        ]) {
          final minimumSize = style?.minimumSize?.resolve(<WidgetState>{});
          expect(minimumSize?.width.isFinite, isTrue, reason: reason);
        }
      }
    }
  });

  testWidgets('themed buttons lay out inside unbounded-width rows and wraps', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(themeId: AppThemeId.minimalClean, isDark: false),
        home: Scaffold(
          body: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  OutlinedButton(onPressed: () {}, child: const Text('나가기')),
                  ElevatedButton(onPressed: () {}, child: const Text('게임 시작')),
                ],
              ),
              Wrap(
                children: [
                  for (var i = 1; i <= 3; i++)
                    ElevatedButton(onPressed: () {}, child: Text('$i')),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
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
