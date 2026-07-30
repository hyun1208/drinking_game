import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/baskin31_settings_screen.dart';
import 'package:drinking_game/src/game/choseong_settings_screen.dart';
import 'package:drinking_game/src/game/game_catalog.dart';
import 'package:drinking_game/src/game/game_rules_screen.dart';
import 'package:drinking_game/src/game/game_type_screen.dart';
import 'package:drinking_game/src/game/nunchi_settings_screen.dart';
import 'package:drinking_game/src/game/roulette_settings_screen.dart';
import 'package:drinking_game/src/game/round_settings_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the game types in the given category', (tester) async {
    final category = gameCatalog.firstWhere((c) => c.id == 'cardGame');
    await tester.pumpWidget(
      MaterialApp(home: GameTypeScreen(code: '123456', category: category)),
    );

    expect(find.text('카드 뽑기'), findsOneWidget);
  });

  testWidgets('tapping 카드 뽑기 opens the round settings screen', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final category = gameCatalog.firstWhere((c) => c.id == 'cardGame');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: GameTypeScreen(code: code, category: category)),
      ),
    );

    await tester.tap(find.text('카드 뽑기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoundSettingsScreen), findsOneWidget);
    expect(find.text('라운드 수'), findsOneWidget);
  });

  testWidgets('shows the game types in the roulette category', (tester) async {
    final category = gameCatalog.firstWhere((c) => c.id == 'roulette');
    await tester.pumpWidget(
      MaterialApp(home: GameTypeScreen(code: '123456', category: category)),
    );

    expect(find.text('룰렛'), findsOneWidget);
  });

  testWidgets('tapping 룰렛 opens the roulette settings screen', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final category = gameCatalog.firstWhere((c) => c.id == 'roulette');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: GameTypeScreen(code: code, category: category)),
      ),
    );

    await tester.tap(find.text('룰렛'));
    await tester.pumpAndSettle();

    expect(find.byType(RouletteSettingsScreen), findsOneWidget);
  });

  testWidgets('shows the game types in the talkGuess category', (tester) async {
    final category = gameCatalog.firstWhere((c) => c.id == 'talkGuess');
    await tester.pumpWidget(
      MaterialApp(home: GameTypeScreen(code: '123456', category: category)),
    );

    expect(find.text('훈민정음'), findsOneWidget);
  });

  testWidgets('tapping 훈민정음 opens the choseong settings screen', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final category = gameCatalog.firstWhere((c) => c.id == 'talkGuess');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: GameTypeScreen(code: code, category: category)),
      ),
    );

    await tester.tap(find.text('훈민정음'));
    await tester.pumpAndSettle();

    expect(find.byType(ChoseongSettingsScreen), findsOneWidget);
  });

  testWidgets('tapping 31 게임 opens baskin31 settings', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final category = gameCatalog.firstWhere((c) => c.id == 'reaction');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: GameTypeScreen(code: code, category: category)),
      ),
    );

    await tester.tap(find.text('31 게임'));
    await tester.pumpAndSettle();

    expect(find.byType(Baskin31SettingsScreen), findsOneWidget);
  });

  testWidgets('tapping guide game opens rules screen', (tester) async {
    final category = gameCatalog.firstWhere((c) => c.id == 'cardGame');
    await tester.pumpWidget(
      MaterialApp(home: GameTypeScreen(code: '123456', category: category)),
    );

    await tester.tap(find.text('병뚜껑 꼬리치기'));
    await tester.pumpAndSettle();

    expect(find.byType(GameRulesScreen), findsOneWidget);
    expect(find.textContaining('오프라인으로 진행하는 게임입니다'), findsOneWidget);
  });

  testWidgets('tapping 눈치게임 opens nunchi settings', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final category = gameCatalog.firstWhere((c) => c.id == 'reaction');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: GameTypeScreen(code: code, category: category)),
      ),
    );

    await tester.tap(find.text('눈치게임'));
    await tester.pumpAndSettle();

    expect(find.byType(NunchiSettingsScreen), findsOneWidget);
  });
}
