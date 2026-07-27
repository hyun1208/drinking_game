import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_theme_id.dart';

ThemeData buildAppTheme({required AppThemeId themeId, required bool isDark}) {
  final brightness = isDark ? Brightness.dark : Brightness.light;
  switch (themeId) {
    case AppThemeId.neonParty:
      return ThemeData(
        useMaterial3: true,
        brightness: brightness,
        scaffoldBackgroundColor: isDark ? const Color(0xFF131018) : const Color(0xFFF5F0FA),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF3EA5),
          brightness: brightness,
        ).copyWith(
          secondary: const Color(0xFF3EE6E0),
          tertiary: const Color(0xFF8B3EFF),
        ),
        textTheme: _buildTextTheme(isDark ? Colors.white : const Color(0xFF2B1E38)),
      );
    case AppThemeId.minimalClean:
      return ThemeData(
        useMaterial3: true,
        brightness: brightness,
        scaffoldBackgroundColor: isDark ? const Color(0xFF242220) : const Color(0xFFFAF7F2),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE8603C),
          brightness: brightness,
        ).copyWith(
          secondary: const Color(0xFF8A8580),
          tertiary: const Color(0xFF2E3192),
        ),
        textTheme: _buildTextTheme(isDark ? const Color(0xFFF2ECE4) : const Color(0xFF2B2B2B)),
      );
  }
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
