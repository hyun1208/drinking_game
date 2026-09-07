import '../firestore/pending_timestamp.dart';

enum RoomStatus { waiting, playing, ended }

class Room {
  const Room({
    required this.code,
    required this.hostUid,
    required this.roomName,
    required this.status,
    required this.selectedGameType,
    required this.gameSelectorUid,
    required this.createdAt,
    required this.lastActivityAt,
    required this.totalRounds,
    required this.pickTimeLimitSec,
    required this.hasPassword,
    required this.customMissions,
    required this.customWords,
    this.passwordSalt,
  });

  final String code;
  final String hostUid;
  final String roomName;
  final RoomStatus status;
  final String selectedGameType;
  final String gameSelectorUid;
  final DateTime createdAt;
  final DateTime lastActivityAt;
  final int totalRounds;
  final int pickTimeLimitSec;
  final bool hasPassword;
  final String? passwordSalt;
  final List<String> customMissions;
  final List<String> customWords;

  bool isHost(String uid) => hostUid == uid;

  factory Room.fromMap(String code, Map<String, dynamic> map) {
    final roundSettings = map['roundSettings'] as Map<String, dynamic>;
    final legacyPassword = map['password'] as String?;
    final hasPasswordField = map['hasPassword'] as bool?;
    return Room(
      code: code,
      hostUid: map['hostUid'] as String,
      roomName: map['roomName'] as String,
      status: RoomStatus.values.byName(map['status'] as String),
      selectedGameType: map['selectedGameType'] as String,
      gameSelectorUid: map['gameSelectorUid'] as String,
      createdAt: timestampOrNow(map['createdAt']),
      lastActivityAt: timestampOrNow(map['lastActivityAt']),
      totalRounds: roundSettings['totalRounds'] as int,
      pickTimeLimitSec: roundSettings['pickTimeLimitSec'] as int,
      hasPassword: hasPasswordField ??
          (legacyPassword != null && legacyPassword.isNotEmpty),
      passwordSalt: map['passwordSalt'] as String?,
      customMissions: (map['customMissions'] as List<dynamic>?)?.cast<String>() ?? [],
      customWords: (map['customWords'] as List<dynamic>?)?.cast<String>() ?? [],
    );
  }
}
