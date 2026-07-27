import 'package:drinking_game/src/app.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/theme/theme_providers.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('wires activeThemeDataProvider into the MaterialApp theme', (tester) async {
    final customTheme = ThemeData(scaffoldBackgroundColor: const Color(0xFF123456));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeThemeDataProvider.overrideWithValue(customTheme),
          firebaseAuthProvider.overrideWithValue(MockFirebaseAuth()),
          firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
        ],
        child: const DrinkingGameApp(),
      ),
    );
    await tester.pump();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme?.scaffoldBackgroundColor, const Color(0xFF123456));
  });

  testWidgets('uses 오늘 술래 as the app title', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(MockFirebaseAuth()),
          firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
        ],
        child: const DrinkingGameApp(),
      ),
    );
    await tester.pump();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, '오늘 술래');
  });
}
