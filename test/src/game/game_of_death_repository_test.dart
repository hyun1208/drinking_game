import 'package:drinking_game/src/game/game_of_death_repository.dart';
import 'package:drinking_game/src/game/game_of_death_round.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late GameOfDeathRepository repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = GameOfDeathRepository(firestore: firestore);
  });

  Future<Map<String, dynamic>> gameData() async {
    final snapshot =
        await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    return snapshot.data()!;
  }

  group('GameOfDeathRepository setPoint', () {
    setUp(() async {
      await firestore.collection('rooms').doc('111111').set({
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
      });
      await repository.startGame(code: '111111', participantUids: ['A', 'B', 'C']);
    });

    test('stores point for participant', () async {
      await repository.setPoint(code: '111111', uid: 'A', targetUid: 'B');

      final data = await gameData();
      final points = (data['points'] as Map<String, dynamic>).cast<String, String>();
      expect(points['A'], 'B');
      expect(data['phase'], GameOfDeathPhase.pointing.name);
    });

    test('transitions to ready when all participants pointed', () async {
      await repository.setPoint(code: '111111', uid: 'A', targetUid: 'B');
      await repository.setPoint(code: '111111', uid: 'B', targetUid: 'C');
      await repository.setPoint(code: '111111', uid: 'C', targetUid: 'A');

      final data = await gameData();
      expect(data['phase'], GameOfDeathPhase.ready.name);
    });

    test('allows updating own point before all pointed', () async {
      await repository.setPoint(code: '111111', uid: 'A', targetUid: 'B');
      await repository.setPoint(code: '111111', uid: 'A', targetUid: 'C');

      final data = await gameData();
      final points = (data['points'] as Map<String, dynamic>).cast<String, String>();
      expect(points['A'], 'C');
      expect(data['phase'], GameOfDeathPhase.pointing.name);
    });
  });

  group('GameOfDeathRepository resolve', () {
    setUp(() async {
      await firestore.collection('rooms').doc('111111').set({
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
      });
      await repository.startGame(code: '111111', participantUids: ['A', 'B', 'C']);
      await repository.setPoint(code: '111111', uid: 'A', targetUid: 'B');
      await repository.setPoint(code: '111111', uid: 'B', targetUid: 'C');
      await repository.setPoint(code: '111111', uid: 'C', targetUid: 'A');
    });

    test('count 2 from A yields loser C', () async {
      await repository.resolve(code: '111111', startUid: 'A', count: 2);

      final data = await gameData();
      expect(data['phase'], GameOfDeathPhase.finished.name);
      expect(data['loserUid'], 'C');
    });

    test('count 1 from A yields loser B', () async {
      await repository.resolve(code: '111111', startUid: 'A', count: 1);

      final data = await gameData();
      expect(data['loserUid'], 'B');
    });
  });

  group('computeGameOfDeathLoser', () {
    test('matches example A->B, B->C, C->A', () {
      const points = {'A': 'B', 'B': 'C', 'C': 'A'};

      expect(
        computeGameOfDeathLoser(points: points, startUid: 'A', count: 2),
        'C',
      );
      expect(
        computeGameOfDeathLoser(points: points, startUid: 'A', count: 1),
        'B',
      );
      expect(
        computeGameOfDeathLoser(points: points, startUid: 'A', count: 3),
        'A',
      );
    });
  });
}
