import 'package:cloud_firestore/cloud_firestore.dart';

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
  final List<String> customMissions;
  final List<String> customWords;

  bool isHost(String uid) => hostUid == uid;

  factory Room.fromMap(String code, Map<String, dynamic> map) {
    final roundSettings = map['roundSettings'] as Map<String, dynamic>;
    final password = map['password'] as String?;
    return Room(
      code: code,
      hostUid: map['hostUid'] as String,
      roomName: map['roomName'] as String,
      status: RoomStatus.values.byName(map['status'] as String),
      selectedGameType: map['selectedGameType'] as String,
      gameSelectorUid: map['gameSelectorUid'] as String,
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      lastActivityAt: (map['lastActivityAt'] as Timestamp).toDate(),
      totalRounds: roundSettings['totalRounds'] as int,
      pickTimeLimitSec: roundSettings['pickTimeLimitSec'] as int,
      hasPassword: password != null && password.isNotEmpty,
      customMissions: (map['customMissions'] as List<dynamic>?)?.cast<String>() ?? [],
      customWords: (map['customWords'] as List<dynamic>?)?.cast<String>() ?? [],
    );
  }
}
