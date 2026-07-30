import 'package:drinking_game/src/game/apartment_repository.dart';
import 'package:drinking_game/src/game/apartment_round.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late ApartmentRepository repo;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repo = ApartmentRepository(firestore: firestore);
    await firestore.collection('rooms').doc('111111').set({
      'status': 'waiting',
      'selectedGameType': 'cardDraw',
    });
  });

  test('raiseHand advances turn and losing on targetFloor finishes', () async {
    await repo.startGame(
      code: '111111',
      targetFloor: 3,
      participantUids: ['u1', 'u2'],
    );

    await repo.raiseHand(code: '111111', uid: 'u1');
    var snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['stackCount'], 1);
    expect(snap.data()!['currentTurnUid'], 'u2');

    await repo.raiseHand(code: '111111', uid: 'u2');
    snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['stackCount'], 2);
    expect(snap.data()!['currentTurnUid'], 'u1');

    await repo.raiseHand(code: '111111', uid: 'u1');
    snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['phase'], ApartmentPhase.finished.name);
    expect(snap.data()!['loserUid'], 'u1');
    expect(snap.data()!['stackCount'], 3);
  });
}
