import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/game/default_missions.dart';
import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/game/game_round.dart';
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
      expect(roomSnapshot.get('selectedGameType'), 'cardDraw');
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

    test(
        'throws ParticipantAlreadyPickedException if the participant already picked a different card',
        () async {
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
      final firstCardId = cardsSnapshot.docs[0].id;
      final secondCardId = cardsSnapshot.docs[1].id;
      await repository.pickCard(code: code, cardId: firstCardId, uid: 'uid-host');

      expect(
        repository.pickCard(code: code, cardId: secondCardId, uid: 'uid-host'),
        throwsA(isA<ParticipantAlreadyPickedException>()),
      );

      final secondCardSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .doc(secondCardId)
          .get();
      expect(secondCardSnapshot.get('pickedByUid'), isNull);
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

    test(
      'resolveRound does not reassign cards or rewrite history for a round that is already revealed',
      () async {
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

        final gameRef = firestore.collection('rooms').doc(code).collection('game').doc('current');
        final cardsRef = gameRef.collection('cards');
        final historyRef = gameRef.collection('history').doc('1');

        // Nobody picks manually, so the first resolveRound() call both
        // assigns the two dealt cards to the two participants and reveals
        // the round.
        await repository.resolveRound(code);

        final revealedCards = await cardsRef.get();
        expect(revealedCards.docs.map((d) => d.get('pickedByUid')).toSet(), {
          'uid-host',
          'uid-guest',
        });
        final baselineHistory = await historyRef.get();
        expect(baselineHistory.exists, isTrue);
        final baselineResults = baselineHistory.get('results');

        // Simulate the exact race this guard exists to prevent: after the
        // round is revealed, reset one card back to unpicked (this is what
        // a stray/late write could look like, and mirrors the shape of
        // state resolveRound reads). With only one unpicked card and
        // exactly one unpicked participant (the one whose card we just
        // cleared), a guard-less resolveRound would have a single,
        // deterministic pair to reassign and would rewrite history/1
        // again. So this setup unambiguously distinguishes "guard fired,
        // body never re-ran" from "guard absent, body re-ran but
        // happened to converge".
        final clearedCardId = revealedCards.docs.first.id;
        await cardsRef.doc(clearedCardId).update({'pickedByUid': null});

        await repository.resolveRound(code);

        final cardsAfterSecondCall = await cardsRef.get();
        expect(
          cardsAfterSecondCall.docs.firstWhere((d) => d.id == clearedCardId).get('pickedByUid'),
          isNull,
          reason: 'resolveRound must not touch cards once the round is already revealed',
        );

        final gameSnapshot = await gameRef.get();
        expect(gameSnapshot.get('phase'), 'revealed');

        final historySnapshotAll = await gameRef.collection('history').get();
        expect(historySnapshotAll.docs, hasLength(1));
        final historyAfterSecondCall = await historyRef.get();
        expect(historyAfterSecondCall.get('results'), baselineResults);
      },
    );
  });

  group('GameRepository startNextRound and watch streams', () {
    test('startNextRound deals a fresh set of cards and advances roundIndex', () async {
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
        totalRounds: 2,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      await repository.resolveRound(code);

      await repository.startNextRound(code);

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('roundIndex'), 2);
      expect(gameSnapshot.get('phase'), 'picking');

      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      expect(cardsSnapshot.docs, hasLength(2));
      for (final card in cardsSnapshot.docs) {
        expect(card.get('pickedByUid'), isNull);
      }

      final historySnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('history')
          .get();
      expect(historySnapshot.docs, hasLength(1));
    });

    test('watchGameRound emits the current round', () async {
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

      final round = await repository.watchGameRound(code).first;

      expect(round?.roundIndex, 1);
      expect(round?.phase, GamePhase.picking);
    });

    test('watchCards emits the current cards', () async {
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

      final cards = await repository.watchCards(code).first;

      expect(cards, hasLength(1));
    });

    test('watchHistory emits round results ordered by roundIndex', () async {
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
        totalRounds: 2,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      await repository.resolveRound(code);
      await repository.startNextRound(code);
      await repository.resolveRound(code);

      final history = await repository.watchHistory(code).first;

      expect(history.map((r) => r.roundIndex), [1, 2]);
    });
  });

  group('GameRepository missionPool', () {
    test('startGame uses the given missionPool instead of the default list', () async {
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
        missionPool: ['커스텀 미션 A'],
      );

      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      for (final card in cardsSnapshot.docs) {
        expect(card.get('missionText'), '커스텀 미션 A');
      }
      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('missionPool'), ['커스텀 미션 A']);
    });

    test('startGame falls back to the default mission list when missionPool is omitted', () async {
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

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('missionPool'), defaultMissions);
    });

    test('startNextRound reuses the original missionPool', () async {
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
        totalRounds: 2,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
        missionPool: ['커스텀 미션 A'],
      );
      await repository.resolveRound(code);

      await repository.startNextRound(code);

      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      for (final card in cardsSnapshot.docs) {
        expect(card.get('missionText'), '커스텀 미션 A');
      }
    });

    test('startNextRound falls back to defaultMissions for a legacy game document without missionPool',
        () async {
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
        totalRounds: 2,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      // Simulate a game/current document written before this feature existed.
      await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .update({'missionPool': FieldValue.delete()});
      await repository.resolveRound(code);

      await repository.startNextRound(code);

      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      for (final card in cardsSnapshot.docs) {
        expect(defaultMissions, contains(card.get('missionText')));
      }
    });
  });
}
