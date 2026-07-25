import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/game/round_result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap parses a history document map into a RoundResult', () {
    final completedAt = DateTime(2026, 1, 1, 12);
    final result = RoundResult.fromMap('1', {
      'roundIndex': 1,
      'results': [
        {'uid': 'uid-1', 'nickname': '홍길동', 'missionText': '한 잔 마시기'},
        {'uid': 'uid-2', 'nickname': '김철수', 'missionText': '미션 없음'},
      ],
      'completedAt': Timestamp.fromDate(completedAt),
    });

    expect(result.roundIndex, 1);
    expect(result.completedAt, completedAt);
    expect(result.entries, hasLength(2));
    expect(result.entries.first.uid, 'uid-1');
    expect(result.entries.first.nickname, '홍길동');
    expect(result.entries.first.missionText, '한 잔 마시기');
    expect(result.entries.last.missionText, '미션 없음');
  });
}
