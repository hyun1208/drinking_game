import 'package:drinking_game/src/game/son_byeong_ho_repository.dart';
import 'package:drinking_game/src/game/son_byeong_ho_round.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SonByeongHoRepository foldFinger', () {
    late FakeFirebaseFirestore firestore;
    late RoomRepository roomRepository;
    late SonByeongHoRepository repository;
    late String code;

    setUp(() async {
      firestore = FakeFirebaseFirestore();
      roomRepository = RoomRepository(firestore: firestore);
      repository = SonByeongHoRepository(firestore: firestore);
      code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      await repository.startGame(
        code: code,
        participantUids: ['uid-host', 'uid-guest'],
      );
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

    test('decrements fingers on fold', () async {
      await repository.foldFinger(code: code, uid: 'uid-host');

      final data = await gameData();
      final fingers = (data['fingers'] as Map<String, dynamic>).cast<String, int>();
      expect(fingers['uid-host'], 4);
      expect(data['phase'], SonByeongHoPhase.playing.name);
    });

    test('finishes game when fingers reach 0', () async {
      for (var i = 0; i < 5; i++) {
        await repository.foldFinger(code: code, uid: 'uid-guest');
      }

      final data = await gameData();
      final fingers = (data['fingers'] as Map<String, dynamic>).cast<String, int>();
      expect(fingers['uid-guest'], 0);
      expect(data['phase'], SonByeongHoPhase.finished.name);
      expect(data['loserUid'], 'uid-guest');
    });
  });

  group('SonByeongHoRepository sayCondition', () {
    test('stores condition and advances turn', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final repository = SonByeongHoRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      await repository.startGame(
        code: code,
        participantUids: ['uid-host', 'uid-guest'],
      );

      await repository.sayCondition(
        code: code,
        uid: 'uid-host',
        text: '안경 쓴 사람',
      );

      final snapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(snapshot.get('lastCondition'), '안경 쓴 사람');
      expect(snapshot.get('currentTurnUid'), 'uid-guest');
    });
  });
}
