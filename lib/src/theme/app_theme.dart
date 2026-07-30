import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_theme_id.dart';

/// Party card-deck palette.
const kPaper = Color(0xFFFFF7E8);
const kInk = Color(0xFF262016);
const kStampRed = Color(0xFFD9573F);
const kRuleTeal = Color(0xFF1F6075);
const kFelt = Color(0xFFEDE0C2);
const kSuiteNavy = Color(0xFF2E3192);
const kStampShadow = Color(0xFF7E2E20);

ThemeData buildAppTheme({required AppThemeId themeId, required bool isDark}) {
  // minimalClean → bright paper deck; neonParty → dark table variant.
  final usePaperDeck = themeId == AppThemeId.minimalClean;
  final brightness = isDark ? Brightness.dark : Brightness.light;

  final scaffold = usePaperDeck
      ? (isDark ? const Color(0xFF2A241C) : kPaper)
      : (isDark ? const Color(0xFF1A1612) : const Color(0xFFF3E8D6));
  final ink = usePaperDeck
      ? (isDark ? const Color(0xFFF2ECE4) : kInk)
      : (isDark ? const Color(0xFFFFF7E8) : kInk);

  final colorScheme = ColorScheme.fromSeed(
    seedColor: kStampRed,
    brightness: brightness,
  ).copyWith(
    primary: kStampRed,
    onPrimary: kPaper,
    secondary: kRuleTeal,
    onSecondary: kPaper,
    tertiary: kSuiteNavy,
    surface: usePaperDeck ? (isDark ? const Color(0xFF332B22) : kPaper) : scaffold,
    onSurface: ink,
  );

  final radius = BorderRadius.circular(10);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: scaffold,
    colorScheme: colorScheme,
    textTheme: _buildTextTheme(ink),
    appBarTheme: AppBarTheme(
      backgroundColor: scaffold,
      foregroundColor: ink,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.gaegu(
        fontWeight: FontWeight.bold,
        fontSize: 24,
        color: ink,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: kStampRed,
        foregroundColor: kPaper,
        // Width must stay finite: Row/Wrap children get unbounded width.
        minimumSize: const Size(72, 52),
        elevation: 0,
        shadowColor: kStampShadow,
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: GoogleFonts.gaegu(fontWeight: FontWeight.bold, fontSize: 18),
      ).copyWith(
        backgroundColor: WidgetStatePropertyAll(kStampRed),
        overlayColor: WidgetStatePropertyAll(kStampShadow.withValues(alpha: 0.15)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: kRuleTeal,
        minimumSize: const Size(72, 52),
        side: const BorderSide(color: kRuleTeal, width: 2),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: GoogleFonts.gaegu(fontWeight: FontWeight.bold, fontSize: 18),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: kRuleTeal,
        textStyle: GoogleFonts.gaegu(fontWeight: FontWeight.bold, fontSize: 16),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark ? Colors.black.withValues(alpha: 0.2) : kFelt.withValues(alpha: 0.45),
      border: OutlineInputBorder(borderRadius: radius),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: kInk.withValues(alpha: 0.25)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: kRuleTeal, width: 2),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: kFelt,
      labelStyle: GoogleFonts.notoSansKr(color: kInk, fontSize: 12, fontWeight: FontWeight.w600),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    dividerColor: kInk.withValues(alpha: 0.18),
    listTileTheme: ListTileThemeData(
      iconColor: kRuleTeal,
      textColor: ink,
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
    labelLarge: GoogleFonts.gaegu(textStyle: base.labelLarge, fontWeight: FontWeight.bold),
  );
}
