import 'package:drinking_game/src/game/card_up_down_repository.dart';
import 'package:drinking_game/src/game/card_up_down_round.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CardUpDownRepository guess', () {
    test('finishes the game when guess is wrong', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = CardUpDownRepository(
        firestore: firestore,
        randomInt: (_) => 10,
      );
      await repository.startGame(code: code, participantUids: ['uid-host']);

      final gameRef =
          firestore.collection('rooms').doc(code).collection('game').doc('current');
      await gameRef.update({'currentRank': 10});

      await repository.guess(code: code, uid: 'uid-host', isUp: false);

      final snapshot = await gameRef.get();
      expect(snapshot.get('phase'), CardUpDownPhase.finished.name);
      expect(snapshot.get('loserUid'), 'uid-host');
      expect(snapshot.get('resultCorrect'), isFalse);
      expect(snapshot.get('lastDrawn'), 11);
      expect(snapshot.get('lastGuess'), isFalse);
    });

    test('continues when guess is correct', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final repository = CardUpDownRepository(
        firestore: firestore,
        randomInt: (_) => 10,
      );
      await repository.startGame(
        code: code,
        participantUids: ['uid-host', 'uid-guest'],
      );

      final gameRef =
          firestore.collection('rooms').doc(code).collection('game').doc('current');
      await gameRef.update({'currentRank': 10});

      await repository.guess(code: code, uid: 'uid-host', isUp: true);

      final snapshot = await gameRef.get();
      expect(snapshot.get('phase'), CardUpDownPhase.playing.name);
      expect(snapshot.get('currentRank'), 11);
      expect(snapshot.get('currentTurnUid'), 'uid-guest');
      expect(snapshot.get('resultCorrect'), isTrue);
    });
  });
}
