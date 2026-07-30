import '../firestore/pending_timestamp.dart';

class Participant {
  const Participant({
    required this.uid,
    required this.nickname,
    required this.joinedAt,
  });

  final String uid;
  final String nickname;
  final DateTime joinedAt;

  factory Participant.fromMap(String uid, Map<String, dynamic> map) {
    return Participant(
      uid: uid,
      nickname: map['nickname'] as String,
      joinedAt: timestampOrNow(map['joinedAt']),
    );
  }
}
