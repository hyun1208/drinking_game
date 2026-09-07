import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/room/room.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RoomRepository createRoom/joinRoom', () {
    test('createRoom creates a room document and adds the host as a participant', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);

      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );

      expect(code.length, 6);
      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.exists, isTrue);
      expect(roomSnapshot.get('hostUid'), 'uid-host');
      expect(roomSnapshot.get('roomName'), '금요일 파티');
      expect(roomSnapshot.get('status'), 'waiting');
      expect(roomSnapshot.get('gameSelectorUid'), 'uid-host');
      expect(roomSnapshot.get('selectedGameType'), 'cardDraw');
      expect(roomSnapshot.get('hasPassword'), isFalse);
      expect(roomSnapshot.get('passwordSalt'), isNull);
      expect(roomSnapshot.data()!.containsKey('password'), isFalse);
      expect(roomSnapshot.get('customMissions'), <String>[]);
      expect(roomSnapshot.get('customWords'), <String>[]);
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
      expect(hostParticipant.get('lastSeenAt'), isNotNull);
    });

    test('createRoom stores password hash only under private/auth', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);

      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
        password: '1234',
      );

      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('hasPassword'), isTrue);
      expect(roomSnapshot.get('passwordSalt'), isA<String>());
      expect(roomSnapshot.data()!.containsKey('password'), isFalse);

      final auth = await firestore
          .collection('rooms')
          .doc(code)
          .collection('private')
          .doc('auth')
          .get();
      expect(auth.exists, isTrue);
      final stored = auth.get('passwordHash') as String;
      expect(stored, isNot('1234'));
      expect(stored, startsWith('v1\$'));

      final hostParticipant = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-host')
          .get();
      expect(hostParticipant.get('passwordProof'), stored);
    });

    test('createRoom generates a distinct code for each room', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);

      final code1 = await repository.createRoom(
        hostUid: 'uid-host-1',
        hostNickname: '방장1',
        roomName: '방1',
      );
      final code2 = await repository.createRoom(
        hostUid: 'uid-host-2',
        hostNickname: '방장2',
        roomName: '방2',
      );

      expect(code1, isNot(code2));
    });

    test('joinRoom adds a participant to a waiting room without a password', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );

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

    test('joinRoom succeeds with the correct password', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
        password: '1234',
      );

      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자', password: '1234');

      final auth = await firestore
          .collection('rooms')
          .doc(code)
          .collection('private')
          .doc('auth')
          .get();
      final participant = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest')
          .get();
      expect(participant.exists, isTrue);
      expect(participant.get('passwordProof'), auth.get('passwordHash'));
    });

    test('joinRoom throws RoomPasswordIncorrectException when password is missing', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
        password: '1234',
      );

      expect(
        repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자'),
        throwsA(isA<RoomPasswordIncorrectException>()),
      );
      expect(
        repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자', password: ''),
        throwsA(isA<RoomPasswordIncorrectException>()),
      );
      expect(
        repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자', password: '0000'),
        throwsA(isA<RoomPasswordIncorrectException>()),
      );
    });

    test('joinRoom accepts legacy plaintext passwords', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      await firestore.collection('rooms').doc('111111').set({
        'hostUid': 'uid-host',
        'code': '111111',
        'roomName': '레거시',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.now(),
        'lastActivityAt': Timestamp.now(),
        'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(hours: 1))),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': 'legacy-pw',
        'hasPassword': false,
        'customMissions': <String>[],
        'customWords': <String>[],
      });

      await repository.joinRoom(
        code: '111111',
        uid: 'uid-guest',
        nickname: '참가자',
        password: 'legacy-pw',
      );

      final participant = await firestore
          .collection('rooms')
          .doc('111111')
          .collection('participants')
          .doc('uid-guest')
          .get();
      expect(participant.exists, isTrue);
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
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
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

      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final room = await repository.watchRoom(code).first;
      expect(room?.hostUid, 'uid-host');
      expect(room?.roomName, '금요일 파티');
      expect(room?.status, RoomStatus.waiting);
    });
  });

  group('RoomRepository host actions', () {
    test('watchParticipants emits participants ordered by join time', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      final participants = await repository.watchParticipants(code).first;

      expect(participants.map((p) => p.uid), ['uid-host', 'uid-guest']);
    });

    test('watchParticipants keeps participants whose join time is not stored yet', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest')
          .set({'nickname': '참가자'});

      final participants = await repository.watchParticipants(code).first;

      expect(participants.map((p) => p.uid), containsAll(['uid-host', 'uid-guest']));
    });

    test('removeParticipant deletes the participant document', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      await repository.removeParticipant(code: code, uid: 'uid-guest');

      final snapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest')
          .get();
      expect(snapshot.exists, isFalse);
    });

    test('watchIsParticipant reflects participant presence in real time', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      expect(await repository.watchIsParticipant(code, 'uid-guest').first, isTrue);

      await repository.removeParticipant(code: code, uid: 'uid-guest');

      expect(await repository.watchIsParticipant(code, 'uid-guest').first, isFalse);
    });

    test('updateStatus changes the room status', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );

      await repository.updateStatus(code: code, status: RoomStatus.playing);

      final room = await repository.watchRoom(code).first;
      expect(room?.status, RoomStatus.playing);
    });

    test('delegateGameSelector changes gameSelectorUid', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      await repository.delegateGameSelector(code: code, gameSelectorUid: 'uid-guest');

      final room = await repository.watchRoom(code).first;
      expect(room?.gameSelectorUid, 'uid-guest');
    });

    test('transferHost changes hostUid', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      await repository.transferHost(code: code, newHostUid: 'uid-guest');

      final room = await repository.watchRoom(code).first;
      expect(room?.hostUid, 'uid-guest');
    });

    test('deleteRoom removes the room document and all participant documents', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      await repository.deleteRoom(code: code);

      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.exists, isFalse);
      final participants = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .get();
      expect(participants.docs, isEmpty);
    });

    test('deleteRoom removes private/auth without listing private (password room)', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '비밀 파티',
        password: 'secret',
      );

      await repository.deleteRoom(code: code);

      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.exists, isFalse);
      final authSnapshot =
          await firestore.collection('rooms').doc(code).collection('private').doc('auth').get();
      expect(authSnapshot.exists, isFalse);
    });

    test('deleteRoom also removes the game/current document and its cards/history subcollections',
        () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final gameRepository = GameRepository(firestore: firestore);
      await gameRepository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      await gameRepository.resolveRound(code);

      await repository.deleteRoom(code: code);

      final gameRef = firestore.collection('rooms').doc(code).collection('game').doc('current');
      final gameSnapshot = await gameRef.get();
      expect(gameSnapshot.exists, isFalse);
      final cards = await gameRef.collection('cards').get();
      expect(cards.docs, isEmpty);
      final history = await gameRef.collection('history').get();
      expect(history.docs, isEmpty);
    });
  });

  group('RoomRepository custom missions', () {
    test('addCustomMission adds a mission and removeCustomMission removes it', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );

      await repository.addCustomMission(code: code, missionText: '깜짝 미션');

      var roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('customMissions'), ['깜짝 미션']);

      await repository.removeCustomMission(code: code, missionText: '깜짝 미션');

      roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('customMissions'), isEmpty);
    });
  });

  group('RoomRepository custom words', () {
    test('addCustomWord adds a word and removeCustomWord removes it', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );

      await repository.addCustomWord(code: code, word: '삼겹살');

      var roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('customWords'), ['삼겹살']);

      await repository.removeCustomWord(code: code, word: '삼겹살');

      roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('customWords'), isEmpty);
    });
  });

  group('RoomRepository heartbeat and pruning', () {
    test('createRoom and joinRoom both set an initial lastSeenAt for participants', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      final hostSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-host')
          .get();
      final guestSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest')
          .get();
      expect(hostSnapshot.get('lastSeenAt'), isNotNull);
      expect(guestSnapshot.get('lastSeenAt'), isNotNull);
    });

    test('touchLastSeen updates the participant lastSeenAt timestamp', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final participantRef = firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-host');
      await participantRef.update({
        'lastSeenAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(minutes: 5))),
      });

      await repository.touchLastSeen(code: code, uid: 'uid-host');

      final snapshot = await participantRef.get();
      final lastSeenAt = (snapshot.get('lastSeenAt') as Timestamp).toDate();
      expect(DateTime.now().difference(lastSeenAt), lessThan(const Duration(minutes: 1)));
    });

    test('pruneStaleParticipants leaves a participant with no lastSeenAt untouched', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final guestRef = firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest');
      await guestRef.update({'lastSeenAt': FieldValue.delete()});

      await repository.pruneStaleParticipants(code: code);

      expect((await guestRef.get()).exists, isTrue);
    });

    test('pruneStaleParticipants removes a non-host participant stale for more than 10 minutes',
        () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final guestRef = firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest');
      await guestRef.update({
        'lastSeenAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(minutes: 11))),
      });

      await repository.pruneStaleParticipants(code: code);

      expect((await guestRef.get()).exists, isFalse);
      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.exists, isTrue);
    });

    test(
        'pruneStaleParticipants reclaims gameSelectorUid to the host when the selector goes stale',
        () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      await repository.delegateGameSelector(code: code, gameSelectorUid: 'uid-guest');
      final guestRef = firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest');
      await guestRef.update({
        'lastSeenAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(minutes: 11))),
      });

      await repository.pruneStaleParticipants(code: code);

      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('gameSelectorUid'), 'uid-host');
    });

    test('pruneStaleParticipants deletes the whole room when the host goes stale', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final hostRef = firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-host');
      await hostRef.update({
        'lastSeenAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(minutes: 11))),
      });

      await repository.pruneStaleParticipants(code: code);

      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.exists, isFalse);
    });
  });
}
