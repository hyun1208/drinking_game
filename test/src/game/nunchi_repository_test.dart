import 'package:drinking_game/src/game/nunchi_repository.dart';
import 'package:drinking_game/src/game/nunchi_round.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late NunchiRepository repo;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repo = NunchiRepository(firestore: firestore);
    await firestore.collection('rooms').doc('111111').set({
      'status': 'waiting',
      'selectedGameType': 'cardDraw',
    });
  });

  test('claim until one left loses', () async {
    await repo.startGame(
      code: '111111',
      participantUids: ['u1', 'u2', 'u3'],
    );

    await repo.claimNext(code: '111111', uid: 'u1');
    var snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['currentNumber'], 1);
    expect(snap.data()!['phase'], NunchiPhase.playing.name);
    expect((snap.data()!['stood'] as List).cast<String>(), ['u1']);

    await repo.claimNext(code: '111111', uid: 'u2');
    snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['currentNumber'], 2);
    expect(snap.data()!['phase'], NunchiPhase.finished.name);
    expect(snap.data()!['loserUid'], 'u3');
  });

  test('double-claim after stood is no-op', () async {
    await repo.startGame(
      code: '111111',
      participantUids: ['u1', 'u2', 'u3'],
    );

    await repo.claimNext(code: '111111', uid: 'u1');
    await repo.claimNext(code: '111111', uid: 'u1');

    final snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['currentNumber'], 1);
    expect((snap.data()!['stood'] as List).cast<String>(), ['u1']);
    expect(snap.data()!['phase'], NunchiPhase.playing.name);
  });
}
