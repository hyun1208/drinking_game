import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_theme_id.dart';

ThemeData buildAppTheme({required AppThemeId themeId, required bool isDark}) {
  final brightness = isDark ? Brightness.dark : Brightness.light;
  switch (themeId) {
    case AppThemeId.neonParty:
      final colorScheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFFFF3EA5),
        brightness: brightness,
      ).copyWith(
        secondary: const Color(0xFF3EE6E0),
        tertiary: const Color(0xFF8B3EFF),
      );
      return ThemeData(
        useMaterial3: true,
        brightness: brightness,
        scaffoldBackgroundColor: isDark ? const Color(0xFF131018) : const Color(0xFFF5F0FA),
        colorScheme: colorScheme,
        textTheme: _buildTextTheme(isDark ? Colors.white : const Color(0xFF2B1E38)),
        elevatedButtonTheme: _buildElevatedButtonTheme(colorScheme),
      );
    case AppThemeId.minimalClean:
      final colorScheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFFE8603C),
        brightness: brightness,
      ).copyWith(
        secondary: const Color(0xFF8A8580),
        tertiary: const Color(0xFF2E3192),
      );
      return ThemeData(
        useMaterial3: true,
        brightness: brightness,
        scaffoldBackgroundColor: isDark ? const Color(0xFF242220) : const Color(0xFFFAF7F2),
        colorScheme: colorScheme,
        textTheme: _buildTextTheme(isDark ? const Color(0xFFF2ECE4) : const Color(0xFF2B2B2B)),
        elevatedButtonTheme: _buildElevatedButtonTheme(colorScheme),
      );
  }
}

// Material 3's default ElevatedButton background is auto-derived from the
// color scheme's surface + elevation tint, which assumes the surrounding
// background also comes from that scheme. This app sets a custom
// scaffoldBackgroundColor independently, so that assumption doesn't hold --
// the default button background can end up nearly the same shade as the
// page behind it (especially in dark mode), making buttons hard to see.
// Pinning the button to colorScheme.primary/onPrimary guarantees strong,
// theme-appropriate contrast regardless of the custom background.
ElevatedButtonThemeData _buildElevatedButtonTheme(ColorScheme colorScheme) {
  return ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: colorScheme.primary,
      foregroundColor: colorScheme.onPrimary,
      minimumSize: const Size.fromHeight(48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: GoogleFonts.gaegu(fontWeight: FontWeight.bold, fontSize: 18),
    ),
  );
}

TextTheme _buildTextTheme(Color textColor) {
  final base = GoogleFonts.notoSansKrTextTheme().apply(
    bodyColor: textColor,
    displayColor: textColor,
  );
  return base.copyWith(
    displayLarge: GoogleFonts.gaegu(textStyle: base.displayLarge, fontWeight: FontWeight.bold),
    displayMedium: GoogleFonts.gaegu(textStyle: base.displayMedium, fontWeight: FontWeight.bold),
    displaySmall: GoogleFonts.gaegu(textStyle: base.displaySmall, fontWeight: FontWeight.bold),
    headlineLarge: GoogleFonts.gaegu(textStyle: base.headlineLarge, fontWeight: FontWeight.bold),
    headlineMedium: GoogleFonts.gaegu(textStyle: base.headlineMedium, fontWeight: FontWeight.bold),
    headlineSmall: GoogleFonts.gaegu(textStyle: base.headlineSmall, fontWeight: FontWeight.bold),
    titleLarge: GoogleFonts.gaegu(textStyle: base.titleLarge, fontWeight: FontWeight.bold),
    // labelLarge is what Material 3 buttons (ElevatedButton, TextButton,
    // ChoiceChip, etc.) use for their text by default -- the design spec
    // calls for the handwriting font on "제목/버튼" (headings AND buttons).
    labelLarge: GoogleFonts.gaegu(textStyle: base.labelLarge, fontWeight: FontWeight.bold),
  );
}
