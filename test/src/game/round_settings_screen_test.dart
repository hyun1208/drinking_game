import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/default_missions.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/game/round_settings_screen.dart';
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
        child: MaterialApp(home: RoundSettingsScreen(code: code)),
      ),
    );
  }

  testWidgets('shows default values and starts the game with them', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    expect(find.text('1'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('totalRounds'), 1);
    expect(gameSnapshot.get('pickTimeLimitSec'), 20);
    expect(gameSnapshot.get('allowDuplicateMissions'), isTrue);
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

  testWidgets('all default missions start checked and are all sent to startGame', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    for (final mission in defaultMissions) {
      final tile = tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, mission),
      );
      expect(tile.value, isTrue);
    }

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    final missionPool = (gameSnapshot.get('missionPool') as List<dynamic>).cast<String>();
    expect(missionPool.toSet(), defaultMissions.toSet());
  });

  testWidgets('unchecking a mission excludes it from the mission pool', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    final excluded = defaultMissions.first;
    await tester.tap(find.widgetWithText(CheckboxListTile, excluded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    final missionPool = (gameSnapshot.get('missionPool') as List<dynamic>).cast<String>();
    expect(missionPool, isNot(contains(excluded)));
  });

  testWidgets('adding a custom mission saves it to the room and includes it checked',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '새 미션 문구'), '깜짝 미션');
    await tester.tap(find.text('추가'));
    await tester.pumpAndSettle();

    expect(find.text('깜짝 미션'), findsOneWidget);
    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('customMissions'), ['깜짝 미션']);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    final missionPool = (gameSnapshot.get('missionPool') as List<dynamic>).cast<String>();
    expect(missionPool, contains('깜짝 미션'));
  });

  testWidgets('a pre-existing custom mission starts checked on a cold mount', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.addCustomMission(code: code, missionText: '깜짝 미션');

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    final tile = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, '깜짝 미션'),
    );
    expect(tile.value, isTrue);
  });

  testWidgets('removing a custom mission deletes it from the room and the checklist',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.addCustomMission(code: code, missionText: '깜짝 미션');

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    expect(find.text('깜짝 미션'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(find.text('깜짝 미션'), findsNothing);
    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('customMissions'), isEmpty);
  });

  testWidgets('shows an error when no missions are selected', (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    for (final mission in defaultMissions) {
      await tester.tap(find.widgetWithText(CheckboxListTile, mission));
      await tester.pump();
    }

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.text('미션을 하나 이상 선택해주세요.'), findsOneWidget);
  });

  testWidgets('전체 선택 checks every mission', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(CheckboxListTile, defaultMissions.first));
    await tester.pumpAndSettle();
    await tester.tap(find.text('전체 선택'));
    await tester.pumpAndSettle();

    for (final mission in defaultMissions) {
      final tile = tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, mission),
      );
      expect(tile.value, isTrue);
    }
  });

  testWidgets('전체 취소 unchecks every mission and blocks starting', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.tap(find.text('전체 취소'));
    await tester.pumpAndSettle();

    for (final mission in defaultMissions) {
      final tile = tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, mission),
      );
      expect(tile.value, isFalse);
    }

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.text('미션을 하나 이상 선택해주세요.'), findsOneWidget);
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
      MaterialPageRoute(builder: (_) => RoundSettingsScreen(code: code)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.text('room-lobby-placeholder'), findsOneWidget);
    expect(find.text('category-placeholder'), findsNothing);
    expect(find.text('type-placeholder'), findsNothing);
  });
}
