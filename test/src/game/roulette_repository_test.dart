import 'package:drinking_game/src/game/default_missions.dart';
import 'package:drinking_game/src/game/roulette_repository.dart';
import 'package:drinking_game/src/game/roulette_round.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('startGame creates a game/current document and sets the room to playing', () async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = RouletteRepository(firestore: firestore);

    await repository.startGame(code: code, totalRounds: 3, mode: RouletteMode.personOnly);

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('gameType'), 'roulette');
    expect(gameSnapshot.get('mode'), 'personOnly');
    expect(gameSnapshot.get('roundIndex'), 1);
    expect(gameSnapshot.get('totalRounds'), 3);
    expect(gameSnapshot.get('phase'), 'idle');
    expect(gameSnapshot.get('missionPool'), defaultMissions);

    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('status'), 'playing');
    expect(roomSnapshot.get('selectedGameType'), 'roulette');
  });

  test('spin in personOnly mode picks a participant and assigns the fixed penalty text',
      () async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = RouletteRepository(firestore: firestore);
    await repository.startGame(code: code, totalRounds: 1, mode: RouletteMode.personOnly);

    await repository.spin(code);

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('phase'), 'revealed');
    expect(gameSnapshot.get('resultUid'), 'uid-host');
    expect(gameSnapshot.get('resultNickname'), '방장');
    expect(gameSnapshot.get('resultMissionText'), personOnlyPenaltyText);

    final historySnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .collection('history')
        .doc('1')
        .get();
    final results = historySnapshot.get('results') as List<dynamic>;
    expect(results, hasLength(1));
    expect(results.first['uid'], 'uid-host');
    expect(results.first['missionText'], personOnlyPenaltyText);
  });

  test('spin in personAndMission mode assigns a mission from the given pool', () async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = RouletteRepository(firestore: firestore);
    await repository.startGame(
      code: code,
      totalRounds: 1,
      mode: RouletteMode.personAndMission,
      missionPool: ['커스텀 미션 A'],
    );

    await repository.spin(code);

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('resultMissionText'), '커스텀 미션 A');
  });

  test('startNextRound advances the round and resets the result fields', () async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = RouletteRepository(firestore: firestore);
    await repository.startGame(code: code, totalRounds: 2, mode: RouletteMode.personOnly);
    await repository.spin(code);

    await repository.startNextRound(code);

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('roundIndex'), 2);
    expect(gameSnapshot.get('phase'), 'idle');
    expect(gameSnapshot.get('resultUid'), isNull);
  });

  test('watchRouletteRound emits the current round', () async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = RouletteRepository(firestore: firestore);
    await repository.startGame(code: code, totalRounds: 1, mode: RouletteMode.personOnly);

    final round = await repository.watchRouletteRound(code).first;

    expect(round, isNotNull);
    expect(round!.mode, RouletteMode.personOnly);
    expect(round.phase, RoulettePhase.idle);
  });
}
