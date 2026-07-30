import 'package:drinking_game/src/game/yi_sun_shin_repository.dart';
import 'package:drinking_game/src/game/yi_sun_shin_round.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('YiSunShinRepository flipCoin', () {
    late FakeFirebaseFirestore firestore;
    late RoomRepository roomRepository;
    late String code;

    setUp(() async {
      firestore = FakeFirebaseFirestore();
      roomRepository = RoomRepository(firestore: firestore);
      code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
    });

    Future<Map<String, dynamic>> gameData() async {
      final snapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      return snapshot.data()!;
    }

    test('heads increments fillLevel and keeps turn', () async {
      final repository = YiSunShinRepository(
        firestore: firestore,
        coinFlip: () => 'heads',
      );
      await repository.startGame(
        code: code,
        maxFills: 5,
        participantUids: ['uid-host', 'uid-guest'],
      );

      await repository.flipCoin(code: code, uid: 'uid-host');

      final data = await gameData();
      expect(data['fillLevel'], 1);
      expect(data['lastFlip'], 'heads');
      expect(data['currentTurnUid'], 'uid-host');
      expect(data['phase'], YiSunShinPhase.playing.name);
    });

    test('heads at maxFills finishes with loser', () async {
      final repository = YiSunShinRepository(
        firestore: firestore,
        coinFlip: () => 'heads',
      );
      await repository.startGame(
        code: code,
        maxFills: 3,
        participantUids: ['uid-host', 'uid-guest'],
      );

      await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .update({'fillLevel': 2});

      await repository.flipCoin(code: code, uid: 'uid-host');

      final data = await gameData();
      expect(data['fillLevel'], 3);
      expect(data['lastFlip'], 'heads');
      expect(data['phase'], YiSunShinPhase.finished.name);
      expect(data['loserUid'], 'uid-host');
    });

    test('tails advances turn', () async {
      final repository = YiSunShinRepository(
        firestore: firestore,
        coinFlip: () => 'tails',
      );
      await repository.startGame(
        code: code,
        maxFills: 5,
        participantUids: ['uid-host', 'uid-guest'],
      );

      await repository.flipCoin(code: code, uid: 'uid-host');

      final data = await gameData();
      expect(data['fillLevel'], 0);
      expect(data['lastFlip'], 'tails');
      expect(data['currentTurnUid'], 'uid-guest');
      expect(data['phase'], YiSunShinPhase.playing.name);
    });
  });
}
