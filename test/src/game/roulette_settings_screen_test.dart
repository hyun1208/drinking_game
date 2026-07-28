import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/default_missions.dart';
import 'package:drinking_game/src/game/roulette_settings_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_lobby_screen.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpSettings(
    WidgetTester tester, {
    required FakeFirebaseFirestore firestore,
    required String code,
  }) {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: RouletteSettingsScreen(code: code)),
      ),
    );
  }

  testWidgets('defaults to 사람 뽑기 mode with no mission checklist shown', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    expect(find.text('1'), findsOneWidget);
    expect(find.text('미션 선택'), findsNothing);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('gameType'), 'roulette');
    expect(gameSnapshot.get('mode'), 'personOnly');
    expect(gameSnapshot.get('totalRounds'), 1);
  });

  testWidgets('increasing the round count changes the value passed to startGame', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('totalRounds'), 2);
  });

  testWidgets('selecting 사람+미션 뽑기 reveals the mission checklist, all checked by default',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.tap(find.text('사람+미션 뽑기'));
    await tester.pumpAndSettle();

    expect(find.text('미션 선택'), findsOneWidget);
    final tile = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, defaultMissions.first),
    );
    expect(tile.value, isTrue);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('mode'), 'personAndMission');
    final missionPool = (gameSnapshot.get('missionPool') as List<dynamic>).cast<String>();
    expect(missionPool.toSet(), defaultMissions.toSet());
  });

  testWidgets('사람+미션 뽑기 with no missions selected shows an error and does not start',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.tap(find.text('사람+미션 뽑기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('전체 취소'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.text('미션을 하나 이상 선택해주세요.'), findsOneWidget);
    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.exists, isFalse);
  });

  testWidgets(
      'starting the game from 3 levels deep pops all the way back to the named room-lobby route',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(
          initialRoute: roomLobbyRouteName,
          routes: {
            roomLobbyRouteName: (_) => const Scaffold(body: Text('room-lobby-placeholder')),
          },
        ),
      ),
    );

    Navigator.of(tester.element(find.text('room-lobby-placeholder'))).push(
      MaterialPageRoute(builder: (_) => const Scaffold(body: Text('category-placeholder'))),
    );
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('category-placeholder'))).push(
      MaterialPageRoute(builder: (_) => const Scaffold(body: Text('type-placeholder'))),
    );
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('type-placeholder'))).push(
      MaterialPageRoute(builder: (_) => RouletteSettingsScreen(code: code)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.text('room-lobby-placeholder'), findsOneWidget);
    expect(find.text('category-placeholder'), findsNothing);
    expect(find.text('type-placeholder'), findsNothing);
  });
}
