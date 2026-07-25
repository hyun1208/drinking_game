import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/game/default_missions.dart';
import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GameRepository startGame', () {
    Future<String> createRoomWithParticipants(
      FirebaseFirestore firestore, {
      required int participantCount,
    }) async {
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      for (var i = 1; i < participantCount; i++) {
        await roomRepository.joinRoom(code: code, uid: 'uid-guest-$i', nickname: '참가자$i');
      }
      return code;
    }

    Future<Map<String, dynamic>> readGameDoc(FirebaseFirestore firestore, String code) async {
      final snapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      return snapshot.data()!;
    }

    Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> readCards(
      FirebaseFirestore firestore,
      String code,
    ) async {
      final snapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      return snapshot.docs;
    }

    test('creates a game/current document and sets the room to playing', () async {
      final firestore = FakeFirebaseFirestore();
      final code = await createRoomWithParticipants(firestore, participantCount: 2);
      final repository = GameRepository(firestore: firestore);

      await repository.startGame(
        code: code,
        totalRounds: 3,
        pickTimeLimitSec: 15,
        allowDuplicateMissions: true,
      );

      final gameData = await readGameDoc(firestore, code);
      expect(gameData['gameType'], 'cardDraw');
      expect(gameData['roundIndex'], 1);
      expect(gameData['totalRounds'], 3);
      expect(gameData['pickTimeLimitSec'], 15);
      expect(gameData['allowDuplicateMissions'], isTrue);
      expect(gameData['phase'], 'picking');

      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('status'), 'playing');
    });

    test('deals one card per participant', () async {
      final firestore = FakeFirebaseFirestore();
      final code = await createRoomWithParticipants(firestore, participantCount: 3);
      final repository = GameRepository(firestore: firestore);

      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );

      final cards = await readCards(firestore, code);
      expect(cards, hasLength(3));
      for (final card in cards) {
        expect(card.get('pickedByUid'), isNull);
        expect(defaultMissions, contains(card.get('missionText')));
      }
    });

    test('assigns "미션 없음" to extra participants when duplicates are disallowed', () async {
      final firestore = FakeFirebaseFirestore();
      final participantCount = defaultMissions.length + 2;
      final code = await createRoomWithParticipants(firestore, participantCount: participantCount);
      final repository = GameRepository(firestore: firestore);

      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: false,
      );

      final cards = await readCards(firestore, code);
      expect(cards, hasLength(participantCount));
      final missionTexts = cards.map((c) => c.get('missionText') as String).toList();
      final noMissionCount = missionTexts.where((m) => m == noMissionText).length;
      expect(noMissionCount, 2);
      final uniqueMissions = missionTexts.where((m) => m != noMissionText).toSet();
      expect(uniqueMissions.length, defaultMissions.length);
    });

    test('clears previous history when starting a new game', () async {
      final firestore = FakeFirebaseFirestore();
      final code = await createRoomWithParticipants(firestore, participantCount: 1);
      await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('history')
          .doc('1')
          .set({
        'roundIndex': 1,
        'results': [],
        'completedAt': FieldValue.serverTimestamp(),
      });
      final repository = GameRepository(firestore: firestore);

      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );

      final historySnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('history')
          .get();
      expect(historySnapshot.docs, isEmpty);
    });
  });

  group('GameRepository pickCard', () {
    test('marks an unpicked card as picked', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = GameRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      final cardId = cardsSnapshot.docs.first.id;

      await repository.pickCard(code: code, cardId: cardId, uid: 'uid-host');

      final cardSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .doc(cardId)
          .get();
      expect(cardSnapshot.get('pickedByUid'), 'uid-host');
    });

    test('throws CardAlreadyPickedException for an already-picked card', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final repository = GameRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      final cardId = cardsSnapshot.docs.first.id;
      await repository.pickCard(code: code, cardId: cardId, uid: 'uid-host');

      expect(
        repository.pickCard(code: code, cardId: cardId, uid: 'uid-guest'),
        throwsA(isA<CardAlreadyPickedException>()),
      );
    });
  });

  group('GameRepository resolveRound', () {
    test('assigns unpicked cards to participants who have not picked, and reveals', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final repository = GameRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      await repository.pickCard(code: code, cardId: cardsSnapshot.docs.first.id, uid: 'uid-host');

      await repository.resolveRound(code);

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('phase'), 'revealed');

      final finalCards = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      final pickedUids = finalCards.docs.map((d) => d.get('pickedByUid')).toSet();
      expect(pickedUids, {'uid-host', 'uid-guest'});

      final historySnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('history')
          .doc('1')
          .get();
      expect(historySnapshot.exists, isTrue);
      final results = historySnapshot.get('results') as List<dynamic>;
      expect(results, hasLength(2));
      final nicknames = results.map((r) => r['nickname']).toSet();
      expect(nicknames, {'방장', '참가자'});
    });

    test('does nothing if the round is already revealed', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = GameRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      await repository.resolveRound(code);

      await repository.resolveRound(code);

      final historySnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('history')
          .get();
      expect(historySnapshot.docs, hasLength(1));
    });
  });
}
