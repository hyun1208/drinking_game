import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/room/participant.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap parses a Firestore document map into a Participant', () {
    final joinedAt = DateTime(2026, 1, 1, 12);
    final map = {
      'nickname': '홍길동',
      'joinedAt': Timestamp.fromDate(joinedAt),
    };

    final participant = Participant.fromMap('uid-1', map);

    expect(participant.uid, 'uid-1');
    expect(participant.nickname, '홍길동');
    expect(participant.joinedAt, joinedAt);
  });

  test('fromMap keeps the participant while joinedAt is still a pending server timestamp', () {
    final map = {'nickname': '홍길동', 'joinedAt': null};

    final participant = Participant.fromMap('uid-1', map);

    expect(participant.nickname, '홍길동');
    expect(participant.joinedAt, isNotNull);
  });
}
