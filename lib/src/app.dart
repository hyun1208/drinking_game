import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'theme/theme_providers.dart';
import 'widgets/auth_gate.dart';

class DrinkingGameApp extends ConsumerWidget {
  const DrinkingGameApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(activeThemeDataProvider);
    return MaterialApp(
      title: '술게임',
      theme: theme,
      home: const AuthGate(),
    );
  }
}
