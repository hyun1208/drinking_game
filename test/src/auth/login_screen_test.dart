import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/auth/login_screen.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows a Google continue button', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [firebaseAuthProvider.overrideWithValue(MockFirebaseAuth())],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    expect(find.text('Google로 계속'), findsOneWidget);
  });

  testWidgets('shows an error message when sign-in fails', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [firebaseAuthProvider.overrideWithValue(MockFirebaseAuth())],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    await tester.tap(find.text('Google로 계속'));
    await tester.pumpAndSettle();

    expect(find.textContaining('로그인에 실패했습니다'), findsOneWidget);
  });

  testWidgets('shows the app name and Google continue copy', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [firebaseAuthProvider.overrideWithValue(MockFirebaseAuth())],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    expect(find.text('오늘 술래'), findsOneWidget);
    expect(find.text('Google 계정으로 계속'), findsOneWidget);
  });
}
