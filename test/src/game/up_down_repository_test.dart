import 'dart:math';

import 'package:drinking_game/src/game/up_down_repository.dart';
import 'package:drinking_game/src/game/up_down_round.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

Future<String> _createRoomWithParticipants(FakeFirebaseFirestore firestore) async {
  final roomRepository = RoomRepository(firestore: firestore);
  final code = await roomRepository.createRoom(
    hostUid: 'uid-a',
    hostNickname: 'A',
    roomName: '업다운 테스트',
  );
  await roomRepository.joinRoom(code: code, uid: 'uid-b', nickname: 'B');
  await roomRepository.joinRoom(code: code, uid: 'uid-c', nickname: 'C');
  return code;
}

void main() {
  test('wrong guess narrows range and advances turn', () async {
    final firestore = FakeFirebaseFirestore();
    final code = await _createRoomWithParticipants(firestore);
    const secretNumber = 42;
    final repository = UpDownRepository(
      firestore: firestore,
      random: Random(0),
    );

    await repository.startGame(
      code: code,
      min: 1,
      max: 100,
      participantUids: ['uid-a', 'uid-b', 'uid-c'],
      penaltyMode: UpDownPenaltyMode.answerer,
    );

    await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .update({'secretNumber': secretNumber});

    await repository.guess(code: code, uid: 'uid-a', value: 30);

    final snapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();

    expect(snapshot.get('phase'), 'playing');
    expect(snapshot.get('lastGuess'), 30);
    expect(snapshot.get('lastHint'), 'up');
    expect(snapshot.get('low'), 31);
    expect(snapshot.get('high'), 100);
    expect(snapshot.get('currentTurnUid'), 'uid-b');
  });

  test('correct guess finishes with answerer penalty', () async {
    final firestore = FakeFirebaseFirestore();
    final code = await _createRoomWithParticipants(firestore);
    const secretNumber = 42;
    final repository = UpDownRepository(
      firestore: firestore,
      random: Random(0),
    );

    await repository.startGame(
      code: code,
      min: 1,
      max: 100,
      participantUids: ['uid-a', 'uid-b', 'uid-c'],
      penaltyMode: UpDownPenaltyMode.answerer,
    );

    await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .update({'secretNumber': secretNumber});

    await repository.guess(code: code, uid: 'uid-a', value: secretNumber);

    final snapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();

    expect(snapshot.get('phase'), 'finished');
    expect(snapshot.get('lastGuess'), secretNumber);
    expect(snapshot.get('lastHint'), 'correct');
    expect(snapshot.get('penaltyUids'), ['uid-a']);
  });
}
