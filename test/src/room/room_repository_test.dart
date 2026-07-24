import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/room/room.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RoomRepository createRoom/joinRoom', () {
    test('createRoom creates a room document and adds the host as a participant', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);

      final code = await repository.createRoom(hostUid: 'uid-host', hostNickname: '방장');

      expect(code.length, 6);
      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.exists, isTrue);
      expect(roomSnapshot.get('hostUid'), 'uid-host');
      expect(roomSnapshot.get('status'), 'waiting');
      expect(roomSnapshot.get('gameSelectorUid'), 'uid-host');
      expect(roomSnapshot.get('selectedGameType'), 'cardDraw');
      final expiresAt = (roomSnapshot.get('expiresAt') as Timestamp).toDate();
      expect(expiresAt.isAfter(DateTime.now().add(const Duration(minutes: 55))), isTrue);
      expect(expiresAt.isBefore(DateTime.now().add(const Duration(hours: 1, minutes: 5))), isTrue);

      final hostParticipant = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-host')
          .get();
      expect(hostParticipant.exists, isTrue);
      expect(hostParticipant.get('nickname'), '방장');
    });

    test('createRoom generates a distinct code for each room', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);

      final code1 = await repository.createRoom(hostUid: 'uid-host-1', hostNickname: '방장1');
      final code2 = await repository.createRoom(hostUid: 'uid-host-2', hostNickname: '방장2');

      expect(code1, isNot(code2));
    });

    test('joinRoom adds a participant to a waiting room and touches activity', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(hostUid: 'uid-host', hostNickname: '방장');

      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      final participant = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest')
          .get();
      expect(participant.exists, isTrue);
      expect(participant.get('nickname'), '참가자');
      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('lastActivityAt'), isNotNull);
    });

    test('joinRoom throws RoomNotFoundException for an unknown code', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);

      expect(
        repository.joinRoom(code: '000000', uid: 'uid-guest', nickname: '참가자'),
        throwsA(isA<RoomNotFoundException>()),
      );
    });

    test('joinRoom throws RoomNotJoinableException when the room is not waiting', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(hostUid: 'uid-host', hostNickname: '방장');
      await firestore.collection('rooms').doc(code).update({'status': 'playing'});

      expect(
        repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자'),
        throwsA(isA<RoomNotJoinableException>()),
      );
    });

    test('watchRoom emits null for a non-existent room and the room after creation', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);

      final missing = await repository.watchRoom('000000').first;
      expect(missing, isNull);

      final code = await repository.createRoom(hostUid: 'uid-host', hostNickname: '방장');
      final room = await repository.watchRoom(code).first;
      expect(room?.hostUid, 'uid-host');
      expect(room?.status, RoomStatus.waiting);
    });
  });
}
