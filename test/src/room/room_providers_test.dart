import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room.dart';
import 'package:drinking_game/src/room/room_providers.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('roomProvider emits the created room', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);

    final code = await container.read(roomRepositoryProvider).createRoom(
          hostUid: 'uid-host',
          hostNickname: '방장',
          roomName: '금요일 파티',
        );

    final subscription = container.listen(roomProvider(code), (_, __) {});
    addTearDown(subscription.close);

    final room = await container.read(roomProvider(code).future);

    expect(room?.status, RoomStatus.waiting);
    expect(room?.roomName, '금요일 파티');
  });

  test('roomParticipantsProvider emits participants for the room', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);
    final repository = container.read(roomRepositoryProvider);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    final subscription = container.listen(roomParticipantsProvider(code), (_, __) {});
    addTearDown(subscription.close);

    final participants = await container.read(roomParticipantsProvider(code).future);

    expect(participants.single.uid, 'uid-host');
  });

  test('isRoomParticipantProvider reflects membership for a (code, uid) pair', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);
    final repository = container.read(roomRepositoryProvider);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    final subscription = container.listen(isRoomParticipantProvider((code, 'uid-host')), (_, __) {});
    addTearDown(subscription.close);

    final isParticipant = await container.read(isRoomParticipantProvider((code, 'uid-host')).future);

    expect(isParticipant, isTrue);
  });

  test('waitingRoomsProvider emits rooms that are still waiting', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);
    final repository = container.read(roomRepositoryProvider);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    final subscription = container.listen(waitingRoomsProvider, (_, __) {});
    addTearDown(subscription.close);

    final rooms = await container.read(waitingRoomsProvider.future);

    expect(rooms.map((r) => r.code), [code]);
  });
}
