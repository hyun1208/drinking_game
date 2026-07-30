import '../../room/participant.dart';

/// Resolves participant uids to nicknames, falling back to the uid.
///
/// Callable so screens can keep using `nicknameOf(uid)`.
class NicknameLookup {
  const NicknameLookup(this.participants);

  final List<Participant> participants;

  String call(String uid) {
    for (final participant in participants) {
      if (participant.uid == uid) return participant.nickname;
    }
    return uid;
  }

  /// Marks the signed-in player so they can spot themselves in a list.
  String withMe(String uid, String myUid) {
    final name = call(uid);
    return uid == myUid ? '$name (나)' : name;
  }
}
