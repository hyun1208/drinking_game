import 'package:cloud_firestore/cloud_firestore.dart';

class MissionEntry {
  const MissionEntry({
    required this.uid,
    required this.nickname,
    required this.missionText,
  });

  final String uid;
  final String nickname;
  final String missionText;

  factory MissionEntry.fromMap(Map<String, dynamic> map) {
    return MissionEntry(
      uid: map['uid'] as String,
      nickname: map['nickname'] as String,
      missionText: map['missionText'] as String,
    );
  }
}

class RoundResult {
  const RoundResult({
    required this.roundIndex,
    required this.entries,
    required this.completedAt,
  });

  final int roundIndex;
  final List<MissionEntry> entries;
  final DateTime completedAt;

  factory RoundResult.fromMap(String id, Map<String, dynamic> map) {
    return RoundResult(
      roundIndex: map['roundIndex'] as int,
      entries: (map['results'] as List<dynamic>)
          .map((e) => MissionEntry.fromMap(e as Map<String, dynamic>))
          .toList(),
      completedAt: (map['completedAt'] as Timestamp).toDate(),
    );
  }
}
