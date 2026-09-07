import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/room/room.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Room', () {
    test('fromMap parses a Firestore document map into a Room', () {
      final createdAt = DateTime(2026, 1, 1, 12);
      final lastActivityAt = DateTime(2026, 1, 1, 12, 30);
      final map = {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(createdAt),
        'lastActivityAt': Timestamp.fromDate(lastActivityAt),
        'expiresAt': Timestamp.fromDate(lastActivityAt),
        'roundSettings': {'totalRounds': 3, 'pickTimeLimitSec': 20},
        'password': null,
      };

      final room = Room.fromMap('123456', map);

      expect(room.code, '123456');
      expect(room.hostUid, 'uid-host');
      expect(room.roomName, '금요일 파티');
      expect(room.status, RoomStatus.waiting);
      expect(room.selectedGameType, 'cardDraw');
      expect(room.gameSelectorUid, 'uid-host');
      expect(room.createdAt, createdAt);
      expect(room.lastActivityAt, lastActivityAt);
      expect(room.totalRounds, 3);
      expect(room.pickTimeLimitSec, 20);
      expect(room.hasPassword, isFalse);
    });

    test('fromMap parses the room while server timestamps are still pending', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': null,
        'lastActivityAt': null,
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': null,
      });

      expect(room.roomName, '금요일 파티');
      expect(room.createdAt, isNotNull);
      expect(room.lastActivityAt, isNotNull);
    });

    test('hasPassword is true when hasPassword field is set', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'hasPassword': true,
        'passwordSalt': 'abcd',
      });

      expect(room.hasPassword, isTrue);
      expect(room.passwordSalt, 'abcd');
    });

    test('hasPassword falls back to legacy password field', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': '1234',
      });

      expect(room.hasPassword, isTrue);
    });

    test('isHost returns true only for the hostUid', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'playing',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': null,
      });

      expect(room.isHost('uid-host'), isTrue);
      expect(room.isHost('uid-other'), isFalse);
    });

    test('status parses playing and ended values', () {
      expect(RoomStatus.values.byName('playing'), RoomStatus.playing);
      expect(RoomStatus.values.byName('ended'), RoomStatus.ended);
    });
  });

  group('Room.customMissions', () {
    test('fromMap parses customMissions when present', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': null,
        'customMissions': ['깜짝 미션'],
      });

      expect(room.customMissions, ['깜짝 미션']);
    });

    test('fromMap defaults customMissions to an empty list when absent', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': null,
      });

      expect(room.customMissions, isEmpty);
    });
  });

  group('Room.customWords', () {
    test('fromMap parses customWords when present', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': null,
        'customWords': ['삼겹살'],
      });

      expect(room.customWords, ['삼겹살']);
    });

    test('fromMap defaults customWords to an empty list when absent', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': null,
      });

      expect(room.customWords, isEmpty);
    });
  });
}
