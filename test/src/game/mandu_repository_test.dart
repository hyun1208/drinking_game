import 'package:drinking_game/src/game/mandu_repository.dart';
import 'package:drinking_game/src/game/mandu_round.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late ManduRepository repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = ManduRepository(firestore: firestore);
  });

  Future<Map<String, dynamic>> gameData() async {
    final snapshot =
        await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    return snapshot.data()!;
  }

  group('nextActiveTurnUid', () {
    test('skips inactive players', () {
      expect(
        nextActiveTurnUid(
          order: ['A', 'B', 'C'],
          currentUid: 'A',
          active: {'A': false, 'B': true, 'C': true},
        ),
        'B',
      );
      expect(
        nextActiveTurnUid(
          order: ['A', 'B', 'C'],
          currentUid: 'B',
          active: {'A': false, 'B': true, 'C': true},
        ),
        'C',
      );
      expect(
        nextActiveTurnUid(
          order: ['A', 'B', 'C'],
          currentUid: 'C',
          active: {'A': false, 'B': true, 'C': true},
        ),
        'B',
      );
    });
  });

  group('ManduRepository playFinger', () {
    setUp(() async {
      await firestore.collection('rooms').doc('111111').set({
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
      });
      await repository.startGame(code: '111111', participantUids: ['A', 'B', 'C']);
    });

    test('eliminates player when total becomes divisible by 10', () async {
      await repository.playFinger(code: '111111', uid: 'A', value: 10);

      final data = await gameData();
      expect(data['total'], 10);
      expect((data['active'] as Map<String, dynamic>)['A'], false);
      expect(data['currentTurnUid'], 'B');
      expect(data['phase'], ManduPhase.playing.name);
    });

    test('last remaining active player loses', () async {
      await repository.playFinger(code: '111111', uid: 'A', value: 10);
      await repository.playFinger(code: '111111', uid: 'B', value: 5);
      await repository.playFinger(code: '111111', uid: 'C', value: 5);

      final data = await gameData();
      expect(data['total'], 20);
      expect((data['active'] as Map<String, dynamic>)['A'], false);
      expect((data['active'] as Map<String, dynamic>)['C'], false);
      expect((data['active'] as Map<String, dynamic>)['B'], true);
      expect(data['phase'], ManduPhase.finished.name);
      expect(data['loserUid'], 'B');
    });

    test('two players: one hit finishes immediately', () async {
      await firestore.collection('rooms').doc('222222').set({
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
      });
      await repository.startGame(code: '222222', participantUids: ['A', 'B']);
      await repository.playFinger(code: '222222', uid: 'A', value: 10);

      final snap =
          await firestore.collection('rooms').doc('222222').collection('game').doc('current').get();
      expect(snap.data()!['phase'], ManduPhase.finished.name);
      expect(snap.data()!['loserUid'], 'B');
    });

    test('rejects invalid finger values', () async {
      await repository.playFinger(code: '111111', uid: 'A', value: 3);

      final data = await gameData();
      expect(data['total'], 0);
      expect(data['currentTurnUid'], 'A');
    });

    test('rejects play when not your turn', () async {
      await repository.playFinger(code: '111111', uid: 'B', value: 5);

      final data = await gameData();
      expect(data['total'], 0);
      expect(data['currentTurnUid'], 'A');
    });
  });
}
