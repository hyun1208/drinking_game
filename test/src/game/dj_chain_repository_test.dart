import 'package:drinking_game/src/game/dj_chain_repository.dart';
import 'package:drinking_game/src/game/dj_chain_round.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DjChainRepository submitTitle', () {
    test('finishes the game when a duplicate title is submitted', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final repository = DjChainRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        artistName: '아이유',
        participantUids: ['uid-host', 'uid-guest'],
      );

      await repository.submitTitle(code: code, uid: 'uid-host', title: '밤편지');
      await repository.submitTitle(code: code, uid: 'uid-guest', title: '  밤편지  ');

      final snapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(snapshot.get('phase'), DjChainPhase.finished.name);
      expect(snapshot.get('loserUid'), 'uid-guest');
    });

    test('advances turn when title is unique', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final repository = DjChainRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        artistName: '아이유',
        participantUids: ['uid-host', 'uid-guest'],
      );

      await repository.submitTitle(code: code, uid: 'uid-host', title: '밤편지');

      final snapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(snapshot.get('phase'), DjChainPhase.playing.name);
      expect(snapshot.get('currentTurnUid'), 'uid-guest');
      expect(snapshot.get('usedTitles'), ['밤편지']);
    });
  });
}
