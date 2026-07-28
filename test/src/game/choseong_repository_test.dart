import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/game/choseong_repository.dart';
import 'package:drinking_game/src/game/choseong_round.dart';
import 'package:drinking_game/src/game/default_choseong_words.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChoseongRepository startGame', () {
    test('creates a game/current document and sets the room to playing', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);

      await repository.startGame(code: code, totalRounds: 3, guessTimeLimitSec: 15);

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('gameType'), 'choseong');
      expect(gameSnapshot.get('roundIndex'), 1);
      expect(gameSnapshot.get('totalRounds'), 3);
      expect(gameSnapshot.get('guessTimeLimitSec'), 15);
      expect(gameSnapshot.get('phase'), 'guessing');
      expect(defaultChoseongWords, contains(gameSnapshot.get('word')));

      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('status'), 'playing');
      expect(roomSnapshot.get('selectedGameType'), 'choseong');
    });

    test('uses the given wordPool instead of the default list', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);

      await repository.startGame(
        code: code,
        totalRounds: 1,
        guessTimeLimitSec: 20,
        wordPool: ['커스텀단어'],
      );

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('word'), '커스텀단어');
      expect(gameSnapshot.get('wordPool'), ['커스텀단어']);
    });

    test('clears previous history and guesses when starting a new game', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final gameRef =
          firestore.collection('rooms').doc(code).collection('game').doc('current');
      await gameRef.collection('history').doc('1').set({
        'roundIndex': 1,
        'results': [],
        'completedAt': FieldValue.serverTimestamp(),
      });
      await gameRef.collection('guesses').doc('uid-host').set({'solved': true});
      final repository = ChoseongRepository(firestore: firestore);

      await repository.startGame(code: code, totalRounds: 1, guessTimeLimitSec: 20);

      final historySnapshot = await gameRef.collection('history').get();
      expect(historySnapshot.docs, isEmpty);
      final guessesSnapshot = await gameRef.collection('guesses').get();
      expect(guessesSnapshot.docs, isEmpty);
    });
  });

  group('ChoseongRepository submitGuess', () {
    test('records a correct guess and returns true', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );

      final isCorrect = await repository.submitGuess(
        code: code,
        uid: 'uid-host',
        guessText: '사과',
      );

      expect(isCorrect, isTrue);
      final guessSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('guesses')
          .doc('uid-host')
          .get();
      expect(guessSnapshot.get('solved'), isTrue);
    });

    test('trims whitespace before comparing', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );

      final isCorrect = await repository.submitGuess(
        code: code,
        uid: 'uid-host',
        guessText: '  사과  ',
      );

      expect(isCorrect, isTrue);
    });

    test('does not record a wrong guess and returns false', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );

      final isCorrect = await repository.submitGuess(
        code: code,
        uid: 'uid-host',
        guessText: '바나나',
      );

      expect(isCorrect, isFalse);
      final guessSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('guesses')
          .doc('uid-host')
          .get();
      expect(guessSnapshot.exists, isFalse);
    });
  });

  group('ChoseongRepository resolveRound', () {
    test('records a mission entry only for participants who did not solve it, and reveals',
        () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );
      await repository.submitGuess(code: code, uid: 'uid-host', guessText: '사과');

      await repository.resolveRound(code);

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('phase'), 'revealed');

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
      expect(results, hasLength(1));
      expect(results.first['uid'], 'uid-guest');
      expect(results.first['nickname'], '참가자');
      expect(results.first['missionText'], choseongPenaltyText);
    });
  });

  group('ChoseongRepository startNextRound and watch streams', () {
    test('startNextRound picks a fresh word, advances roundIndex, and clears guesses',
        () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 2,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );
      await repository.submitGuess(code: code, uid: 'uid-host', guessText: '사과');
      await repository.resolveRound(code);

      await repository.startNextRound(code);

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('roundIndex'), 2);
      expect(gameSnapshot.get('phase'), 'guessing');
      expect(gameSnapshot.get('word'), '사과');

      final guessesSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('guesses')
          .get();
      expect(guessesSnapshot.docs, isEmpty);
    });

    test('watchChoseongRound emits the current round', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(code: code, totalRounds: 1, guessTimeLimitSec: 20);

      final round = await repository.watchChoseongRound(code).first;

      expect(round?.roundIndex, 1);
      expect(round?.phase, ChoseongPhase.guessing);
    });

    test('watchSolvedUids emits the set of uids who have solved the round', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );
      await repository.submitGuess(code: code, uid: 'uid-host', guessText: '사과');

      final solvedUids = await repository.watchSolvedUids(code).first;

      expect(solvedUids, {'uid-host'});
    });

    test('watchHistory emits round results ordered by roundIndex', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 2,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );
      await repository.resolveRound(code);
      await repository.startNextRound(code);
      await repository.resolveRound(code);

      final history = await repository.watchHistory(code).first;

      expect(history.map((r) => r.roundIndex), [1, 2]);
    });
  });
}
