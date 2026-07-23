import 'package:flutter/material.dart';

import 'widgets/auth_gate.dart';

class DrinkingGameApp extends StatelessWidget {
  const DrinkingGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: '술게임',
      home: AuthGate(),
    );
  }
}
