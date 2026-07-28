import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/choseong_settings_screen.dart';
import 'package:drinking_game/src/game/default_choseong_words.dart';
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
        child: MaterialApp(home: ChoseongSettingsScreen(code: code)),
      ),
    );
  }

  testWidgets('shows default values, the word checklist label, and starts the game',
      (tester) async {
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
    expect(find.text('단어 선택'), findsOneWidget);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('totalRounds'), 1);
    expect(gameSnapshot.get('guessTimeLimitSec'), 20);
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

  testWidgets('all default words start checked and are all sent to startGame', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    for (final word in defaultChoseongWords) {
      final tile = tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, word),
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
    final wordPool = (gameSnapshot.get('wordPool') as List<dynamic>).cast<String>();
    expect(wordPool.toSet(), defaultChoseongWords.toSet());
  });

  testWidgets('adding a custom word saves it to the room and includes it checked',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '새 단어'), '삼겹살');
    await tester.tap(find.text('추가'));
    await tester.pumpAndSettle();

    expect(find.text('삼겹살'), findsOneWidget);
    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('customWords'), ['삼겹살']);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    final wordPool = (gameSnapshot.get('wordPool') as List<dynamic>).cast<String>();
    expect(wordPool, contains('삼겹살'));
  });

  testWidgets('shows an error when no words are selected', (tester) async {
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

    for (final word in defaultChoseongWords) {
      await tester.tap(find.widgetWithText(CheckboxListTile, word));
      await tester.pump();
    }

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.text('단어를 하나 이상 선택해주세요.'), findsOneWidget);
  });

  testWidgets('starting the game pops all the way back to the named room-lobby route',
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
      MaterialPageRoute(builder: (_) => ChoseongSettingsScreen(code: code)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.text('room-lobby-placeholder'), findsOneWidget);
    expect(find.text('category-placeholder'), findsNothing);
    expect(find.text('type-placeholder'), findsNothing);
  });
}
