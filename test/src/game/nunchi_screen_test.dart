import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/nunchi_repository.dart';
import 'package:drinking_game/src/game/nunchi_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<String> seedRoom(FakeFirebaseFirestore firestore) async {
    final rooms = RoomRepository(firestore: firestore);
    final code = await rooms.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await rooms.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
    return code;
  }

  Future<void> pumpNunchi(
    WidgetTester tester, {
    required FakeFirebaseFirestore firestore,
    required String code,
    required String myUid,
    required bool isHost,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(
            MockFirebaseAuth(mockUser: MockUser(uid: myUid), signedIn: true),
          ),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: NunchiScreen(code: code, isHost: isHost)),
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }
  }

  testWidgets('playing phase highlights that the player can shout', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await seedRoom(firestore);
    await NunchiRepository(firestore: firestore).startGame(
      code: code,
      participantUids: const ['uid-host', 'uid-guest'],
    );

    await pumpNunchi(
      tester,
      firestore: firestore,
      code: code,
      myUid: 'uid-host',
      isHost: true,
    );

    expect(find.text('지금 외칠 수 있어요'), findsOneWidget);
    expect(find.textContaining('아래 버튼을 누르세요'), findsOneWidget);
    expect(find.text('외치기 (1)'), findsOneWidget);
    expect(find.byTooltip('설명서'), findsOneWidget);
  });

  testWidgets('a player who already stood sees a waiting banner', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await seedRoom(firestore);
    final repository = NunchiRepository(firestore: firestore);
    await repository.startGame(
      code: code,
      participantUids: const ['uid-host', 'uid-guest', 'uid-third'],
    );
    await repository.claimNext(code: code, uid: 'uid-host');

    await pumpNunchi(
      tester,
      firestore: firestore,
      code: code,
      myUid: 'uid-host',
      isHost: true,
    );

    expect(find.text('이미 일어났습니다'), findsOneWidget);
    expect(find.text('외치기 (2)'), findsNothing);
  });

  testWidgets('finished phase shows the shared result panel', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await seedRoom(firestore);
    final repository = NunchiRepository(firestore: firestore);
    await repository.startGame(
      code: code,
      participantUids: const ['uid-host', 'uid-guest'],
    );
    await repository.claimNext(code: code, uid: 'uid-host');

    await pumpNunchi(
      tester,
      firestore: firestore,
      code: code,
      myUid: 'uid-guest',
      isHost: false,
    );

    expect(find.text('참가자님 패배!'), findsOneWidget);
    expect(find.text('한 잔 마시기'), findsOneWidget);
    expect(find.textContaining('방장이 대기실로 옮길 때까지'), findsOneWidget);
    expect(find.text('대기실로'), findsNothing);
  });
}
