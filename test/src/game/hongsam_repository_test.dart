import 'package:drinking_game/src/game/hongsam_repository.dart';
import 'package:drinking_game/src/game/hongsam_round.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late HongsamRepository repo;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repo = HongsamRepository(firestore: firestore);
    await firestore.collection('rooms').doc('111111').set({
      'status': 'waiting',
      'selectedGameType': 'cardDraw',
    });
  });

  test('wrong responder loses', () async {
    await repo.startGame(
      code: '111111',
      participantUids: ['u1', 'u2', 'u3', 'u4'],
    );

    await repo.confirmTargets(
      code: '111111',
      uid: 'u1',
      first: 'u2',
      second: 'u3',
    );

    var snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['phase'], HongsamPhase.responding.name);
    expect(snap.data()!['expectedResponder'], 'u2');

    await repo.respond(code: '111111', uid: 'u4');

    snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['phase'], HongsamPhase.finished.name);
    expect(snap.data()!['loserUid'], 'u4');
  });

  test('successful two responds advances', () async {
    await repo.startGame(
      code: '111111',
      participantUids: ['u1', 'u2', 'u3'],
    );

    await repo.confirmTargets(
      code: '111111',
      uid: 'u1',
      first: 'u2',
      second: 'u3',
    );

    await repo.respond(code: '111111', uid: 'u2');

    var snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['phase'], HongsamPhase.responding.name);
    expect(snap.data()!['step'], 1);
    expect(snap.data()!['expectedResponder'], 'u3');

    await repo.respond(code: '111111', uid: 'u3');

    snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['phase'], HongsamPhase.picking.name);
    expect(snap.data()!['currentTurnUid'], 'u3');
    expect(snap.data()!['step'], 0);
    expect(snap.data()!['expectedResponder'], isNull);
    expect(snap.data()!['nextExpected'], isNull);
  });
}
