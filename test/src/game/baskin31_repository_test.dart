import 'package:drinking_game/src/game/baskin31_repository.dart';
import 'package:drinking_game/src/game/baskin31_round.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late Baskin31Repository repo;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repo = Baskin31Repository(firestore: firestore);
    await firestore.collection('rooms').doc('111111').set({
      'status': 'waiting',
      'selectedGameType': 'cardDraw',
    });
  });

  test('sayNumbers advances and losing on target finishes', () async {
    await repo.startGame(
      code: '111111',
      targetNumber: 5,
      maxSay: 3,
      participantUids: ['u1', 'u2'],
    );

    await repo.sayNumbers(code: '111111', uid: 'u1', count: 3);
    var snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['currentNumber'], 3);
    expect(snap.data()!['currentTurnUid'], 'u2');

    await repo.sayNumbers(code: '111111', uid: 'u2', count: 2);
    snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['phase'], Baskin31Phase.finished.name);
    expect(snap.data()!['loserUid'], 'u2');
  });
}
