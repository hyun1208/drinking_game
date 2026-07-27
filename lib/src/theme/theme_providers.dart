import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'app_theme.dart';
import 'app_theme_id.dart';

final activeThemeDataProvider = Provider<ThemeData>((ref) {
  final profile = ref.watch(currentUserProfileProvider).value;
  if (profile == null) {
    return buildAppTheme(themeId: AppThemeId.neonParty, isDark: true);
  }
  return buildAppTheme(themeId: profile.themeId, isDark: profile.isDarkMode);
});
