import 'package:drinking_game/src/game/catch_mouse_repository.dart';
import 'package:drinking_game/src/game/catch_mouse_round.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late CatchMouseRepository repo;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repo = CatchMouseRepository(firestore: firestore);
    await firestore.collection('rooms').doc('111111').set({
      'status': 'waiting',
      'selectedGameType': 'cardDraw',
    });
  });

  test('startGame initializes round state', () async {
    await repo.startGame(
      code: '111111',
      targetCount: 3,
      participantUids: ['u1', 'u2', 'u3'],
    );

    final snap =
        await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['gameType'], 'catchMouse');
    expect(snap.data()!['targetCount'], 3);
    expect(snap.data()!['catchCount'], 0);
    expect(snap.data()!['currentTurnUid'], 'u1');
    expect(snap.data()!['phase'], CatchMousePhase.playing.name);
  });

  test('sayCatch caught advances count and turn', () async {
    await repo.startGame(
      code: '111111',
      targetCount: 3,
      participantUids: ['u1', 'u2'],
    );

    await repo.sayCatch(code: '111111', uid: 'u1', caught: true);
    var snap =
        await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['catchCount'], 1);
    expect(snap.data()!['currentTurnUid'], 'u2');
  });

  test('sayCatch missed advances turn without increment', () async {
    await repo.startGame(
      code: '111111',
      targetCount: 3,
      participantUids: ['u1', 'u2'],
    );

    await repo.sayCatch(code: '111111', uid: 'u1', caught: false);
    var snap =
        await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['catchCount'], 0);
    expect(snap.data()!['currentTurnUid'], 'u2');
  });

  test('sayCatch caught at target loses like hot potato', () async {
    await repo.startGame(
      code: '111111',
      targetCount: 3,
      participantUids: ['u1', 'u2', 'u3'],
    );

    await repo.sayCatch(code: '111111', uid: 'u1', caught: true);
    await repo.sayCatch(code: '111111', uid: 'u2', caught: true);
    await repo.sayCatch(code: '111111', uid: 'u3', caught: true);

    final snap =
        await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['catchCount'], 3);
    expect(snap.data()!['phase'], CatchMousePhase.finished.name);
    expect(snap.data()!['loserUid'], 'u3');
  });

  test('sayCatch ignores wrong turn uid', () async {
    await repo.startGame(
      code: '111111',
      targetCount: 3,
      participantUids: ['u1', 'u2'],
    );

    await repo.sayCatch(code: '111111', uid: 'u2', caught: true);
    final snap =
        await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['catchCount'], 0);
    expect(snap.data()!['currentTurnUid'], 'u1');
  });
}
