import 'package:drinking_game/src/game/ui/nickname_lookup.dart';
import 'package:drinking_game/src/room/participant.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final participants = [
    Participant(uid: 'u1', nickname: '민수', joinedAt: DateTime(2026, 7, 30)),
    Participant(uid: 'u2', nickname: '영희', joinedAt: DateTime(2026, 7, 30, 1)),
  ];

  test('resolves known uids to nicknames', () {
    final lookup = NicknameLookup(participants);
    expect(lookup('u1'), '민수');
    expect(lookup('u2'), '영희');
  });

  test('falls back to the uid when unknown', () {
    final lookup = NicknameLookup(participants);
    expect(lookup('missing'), 'missing');
    expect(const NicknameLookup([])('u1'), 'u1');
  });

  test('withMe marks the signed-in player', () {
    final lookup = NicknameLookup(participants);
    expect(lookup.withMe('u1', 'u1'), '민수 (나)');
    expect(lookup.withMe('u2', 'u1'), '영희');
  });
}
