import 'package:drinking_game/src/game/strawberry_repository.dart';
import 'package:drinking_game/src/game/strawberry_round.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Map<String, dynamic>> _gameData(FakeFirebaseFirestore firestore) async {
  final snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
  return snap.data()!;
}

void main() {
  late FakeFirebaseFirestore firestore;
  late StrawberryRepository repo;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repo = StrawberryRepository(firestore: firestore);
    await firestore.collection('rooms').doc('111111').set({
      'status': 'waiting',
      'selectedGameType': 'cardDraw',
    });
  });

  test('startGame initializes requiredCount 1 and first turn', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2', 'u3']);

    final data = await _gameData(firestore);
    expect(data['gameType'], 'strawberry');
    expect(data['requiredCount'], 1);
    expect(data['tapCount'], 0);
    expect(data['currentTurnUid'], 'u1');
    expect(data['phase'], StrawberryPhase.playing.name);
  });

  test('successful turn advances requiredCount and next player', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2', 'u3']);

    await repo.tapStrawberry(code: '111111', uid: 'u1');
    await repo.finishTurn(code: '111111', uid: 'u1');

    final data = await _gameData(firestore);
    expect(data['tapCount'], 0);
    expect(data['requiredCount'], 2);
    expect(data['currentTurnUid'], 'u2');
    expect(data['phase'], StrawberryPhase.playing.name);
  });

  test('wrong tap count finishes with loser', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2']);

    await repo.finishTurn(code: '111111', uid: 'u1');

    final data = await _gameData(firestore);
    expect(data['phase'], StrawberryPhase.finished.name);
    expect(data['loserUid'], 'u1');
  });

  test('requiredCount resets to 1 after reaching 8', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2']);

    for (var count = 1; count <= 8; count++) {
      for (var i = 0; i < count; i++) {
        await repo.tapStrawberry(code: '111111', uid: count.isOdd ? 'u1' : 'u2');
      }
      await repo.finishTurn(code: '111111', uid: count.isOdd ? 'u1' : 'u2');
    }

    final data = await _gameData(firestore);
    expect(data['requiredCount'], 1);
    expect(data['phase'], StrawberryPhase.playing.name);
  });

  test('tapStrawberry ignores wrong turn', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2']);

    await repo.tapStrawberry(code: '111111', uid: 'u2');

    final data = await _gameData(firestore);
    expect(data['tapCount'], 0);
  });
}
