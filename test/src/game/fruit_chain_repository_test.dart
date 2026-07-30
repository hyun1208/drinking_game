import 'package:drinking_game/src/game/fruit_chain_repository.dart';
import 'package:drinking_game/src/game/fruit_chain_round.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FruitChainRepository repo;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repo = FruitChainRepository(firestore: firestore);
    await firestore.collection('rooms').doc('111111').set({
      'status': 'waiting',
      'selectedGameType': 'cardDraw',
    });
  });

  Future<Map<String, dynamic>> gameData() async {
    final snap =
        await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    return snap.data()!;
  }

  test('first word ok', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2']);

    await repo.submitNext(code: '111111', uid: 'u1', text: '딸기');

    final data = await gameData();
    expect(data['chain'], ['딸기']);
    expect(data['currentTurnUid'], 'u2');
    expect(data['phase'], FruitChainPhase.playing.name);
  });

  test('duplicate loses', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2']);

    await repo.submitNext(code: '111111', uid: 'u1', text: '딸기');
    await repo.submitNext(code: '111111', uid: 'u2', text: '딸기');

    final data = await gameData();
    expect(data['phase'], FruitChainPhase.finished.name);
    expect(data['loserUid'], 'u2');
  });

  test('invalid word loses', () async {
    await repo.startGame(code: '111111', participantUids: ['u1', 'u2']);

    await repo.submitNext(code: '111111', uid: 'u1', text: '오렌지');

    final data = await gameData();
    expect(data['phase'], FruitChainPhase.finished.name);
    expect(data['loserUid'], 'u1');
  });
}
