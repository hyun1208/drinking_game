import 'package:drinking_game/src/game/bunny_repository.dart';
import 'package:drinking_game/src/game/bunny_round.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Map<String, dynamic>> _gameData(FakeFirebaseFirestore firestore) async {
  final snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
  return snap.data()!;
}

void main() {
  late FakeFirebaseFirestore firestore;
  late BunnyRepository repo;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repo = BunnyRepository(firestore: firestore);
    await firestore.collection('rooms').doc('111111').set({
      'status': 'waiting',
      'selectedGameType': 'cardDraw',
    });
  });

  test('startGame begins in pointing phase', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2', 'u3']);

    final data = await _gameData(firestore);
    expect(data['gameType'], 'bunny');
    expect(data['phase'], BunnyPhase.pointing.name);
    expect(data['currentTurnUid'], 'u1');
    expect(data['targetUid'], isNull);
    expect(data['acked'], isEmpty);
  });

  test('setTarget moves to waitingSides', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2', 'u3']);

    await repo.setTarget(code: '111111', uid: 'u1', targetUid: 'u2');

    final data = await _gameData(firestore);
    expect(data['phase'], BunnyPhase.waitingSides.name);
    expect(data['targetUid'], 'u2');
    expect(data['acked'], isEmpty);
  });

  test('pointing to self loses', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2', 'u3']);

    await repo.setTarget(code: '111111', uid: 'u1', targetUid: 'u1');

    final data = await _gameData(firestore);
    expect(data['phase'], BunnyPhase.finished.name);
    expect(data['loserUid'], 'u1');
  });

  test('both neighbors ack advances turn', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2', 'u3']);

    await repo.setTarget(code: '111111', uid: 'u1', targetUid: 'u2');
    await repo.acknowledgeCarrot(code: '111111', uid: 'u1');
    await repo.acknowledgeCarrot(code: '111111', uid: 'u3');

    final data = await _gameData(firestore);
    expect(data['phase'], BunnyPhase.pointing.name);
    expect(data['currentTurnUid'], 'u2');
    expect(data['targetUid'], isNull);
    expect(data['acked'], isEmpty);
  });

  test('wrong person tapping carrot loses', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2', 'u3']);

    await repo.setTarget(code: '111111', uid: 'u1', targetUid: 'u2');
    await repo.acknowledgeCarrot(code: '111111', uid: 'u2');

    final data = await _gameData(firestore);
    expect(data['phase'], BunnyPhase.finished.name);
    expect(data['loserUid'], 'u2');
  });

  test('two players only need one neighbor ack', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2']);

    await repo.setTarget(code: '111111', uid: 'u1', targetUid: 'u2');
    await repo.acknowledgeCarrot(code: '111111', uid: 'u1');

    final data = await _gameData(firestore);
    expect(data['phase'], BunnyPhase.pointing.name);
    expect(data['currentTurnUid'], 'u2');
  });
}
