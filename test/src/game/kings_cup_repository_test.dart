import 'package:drinking_game/src/game/kings_cup_repository.dart';
import 'package:drinking_game/src/game/kings_cup_round.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KingsCupRepository drawCard', () {
    test('finishes the game when the 4th K is drawn', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final repository = KingsCupRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        participantUids: ['uid-host', 'uid-guest'],
      );

      final gameRef =
          firestore.collection('rooms').doc(code).collection('game').doc('current');
      await gameRef.update({
        'deck': ['K'],
        'kingCount': 3,
        'currentTurnUid': 'uid-host',
      });

      await repository.drawCard(code: code, uid: 'uid-host');

      final snapshot = await gameRef.get();
      expect(snapshot.get('phase'), KingsCupPhase.finished.name);
      expect(snapshot.get('kingCount'), 4);
      expect(snapshot.get('loserUid'), 'uid-host');
      expect(snapshot.get('lastCard'), 'K');
      expect(snapshot.get('lastRule'), '킹스컵에 따르기');
    });
  });
}
