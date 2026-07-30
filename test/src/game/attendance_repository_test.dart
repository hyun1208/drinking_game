import 'package:drinking_game/src/game/attendance_repository.dart';
import 'package:drinking_game/src/game/attendance_round.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late AttendanceRepository repo;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repo = AttendanceRepository(firestore: firestore);
    await firestore.collection('rooms').doc('111111').set({
      'status': 'waiting',
      'selectedGameType': 'cardDraw',
    });
  });

  test('startGame initializes playing round', () async {
    await repo.startGame(
      code: '111111',
      participantUids: ['u1', 'u2', 'u3'],
    );

    final snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['gameType'], 'attendance');
    expect(snap.data()!['phase'], AttendancePhase.playing.name);
    expect(snap.data()!['currentTurnUid'], 'u1');
    expect((snap.data()!['order'] as List).cast<String>(), ['u1', 'u2', 'u3']);

    final room = await firestore.collection('rooms').doc('111111').get();
    expect(room.data()!['status'], 'playing');
    expect(room.data()!['selectedGameType'], 'attendance');
  });

  test('valid move advances turn and stores last selection', () async {
    await repo.startGame(
      code: '111111',
      participantUids: ['u1', 'u2', 'u3'],
    );

    await repo.submitMove(
      code: '111111',
      uid: 'u1',
      pointAtUid: 'u2',
      sayNameUid: 'u3',
    );

    final snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['phase'], AttendancePhase.playing.name);
    expect(snap.data()!['currentTurnUid'], 'u2');
    expect(snap.data()!['lastPointAtUid'], 'u2');
    expect(snap.data()!['lastSayNameUid'], 'u3');
    expect(snap.data()!['pendingResponseUid'], 'u3');
  });

  test('same point and name finishes with loser', () async {
    await repo.startGame(
      code: '111111',
      participantUids: ['u1', 'u2', 'u3'],
    );

    await repo.submitMove(
      code: '111111',
      uid: 'u1',
      pointAtUid: 'u2',
      sayNameUid: 'u2',
    );

    final snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['phase'], AttendancePhase.finished.name);
    expect(snap.data()!['loserUid'], 'u1');
    expect(snap.data()!['pendingResponseUid'], isNull);
  });

  test('wrong turn submit is no-op', () async {
    await repo.startGame(
      code: '111111',
      participantUids: ['u1', 'u2', 'u3'],
    );

    await repo.submitMove(
      code: '111111',
      uid: 'u2',
      pointAtUid: 'u1',
      sayNameUid: 'u3',
    );

    final snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['currentTurnUid'], 'u1');
    expect(snap.data()!['lastPointAtUid'], isNull);
  });

  test('respond clears pending response', () async {
    await repo.startGame(
      code: '111111',
      participantUids: ['u1', 'u2', 'u3'],
    );

    await repo.submitMove(
      code: '111111',
      uid: 'u1',
      pointAtUid: 'u2',
      sayNameUid: 'u3',
    );

    await repo.respond(code: '111111', uid: 'u3');

    final snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['pendingResponseUid'], isNull);
  });

  test('respond by wrong uid is no-op', () async {
    await repo.startGame(
      code: '111111',
      participantUids: ['u1', 'u2', 'u3'],
    );

    await repo.submitMove(
      code: '111111',
      uid: 'u1',
      pointAtUid: 'u2',
      sayNameUid: 'u3',
    );

    await repo.respond(code: '111111', uid: 'u2');

    final snap = await firestore.collection('rooms').doc('111111').collection('game').doc('current').get();
    expect(snap.data()!['pendingResponseUid'], 'u3');
  });
}
