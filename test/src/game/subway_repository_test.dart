import 'package:drinking_game/src/game/subway_repository.dart';
import 'package:drinking_game/src/game/subway_round.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SubwayRepository submitStation', () {
    late FakeFirebaseFirestore firestore;
    late RoomRepository roomRepository;
    late SubwayRepository repository;
    late String code;

    setUp(() async {
      firestore = FakeFirebaseFirestore();
      roomRepository = RoomRepository(firestore: firestore);
      repository = SubwayRepository(firestore: firestore);
      code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      await repository.startGame(
        code: code,
        lineName: '2호선',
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

    test('accepts a valid station and advances turn', () async {
      await repository.submitStation(
        code: code,
        uid: 'uid-host',
        stationName: '강남',
      );

      final data = await gameData();
      expect(data['usedStations'], ['강남']);
      expect(data['currentTurnUid'], 'uid-guest');
      expect(data['phase'], 'playing');
    });

    test('loses on duplicate station', () async {
      await repository.submitStation(
        code: code,
        uid: 'uid-host',
        stationName: '강남',
      );
      await repository.submitStation(
        code: code,
        uid: 'uid-guest',
        stationName: '강남',
      );

      final data = await gameData();
      expect(data['phase'], SubwayPhase.finished.name);
      expect(data['loserUid'], 'uid-guest');
    });

    test('loses on invalid station', () async {
      await repository.submitStation(
        code: code,
        uid: 'uid-host',
        stationName: '없는역',
      );

      final data = await gameData();
      expect(data['phase'], SubwayPhase.finished.name);
      expect(data['loserUid'], 'uid-host');
    });

    test('trims whitespace before validating', () async {
      await repository.submitStation(
        code: code,
        uid: 'uid-host',
        stationName: '  강남  ',
      );

      final data = await gameData();
      expect(data['usedStations'], ['강남']);
      expect(data['phase'], 'playing');
    });
  });
}
