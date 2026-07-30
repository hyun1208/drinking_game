import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'son_byeong_ho_round.dart';
import 'turn_order.dart';

class SonByeongHoRepository {
  SonByeongHoRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  Future<void> startGame({
    required String code,
    required List<String> participantUids,
  }) async {
    final order = List<String>.from(participantUids);
    final fingers = {for (final uid in order) uid: 5};
    await _gameRef(code).set({
      'gameType': 'sonByeongHo',
      'currentTurnUid': order.first,
      'order': order,
      'fingers': fingers,
      'lastCondition': null,
      'phase': SonByeongHoPhase.playing.name,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'sonByeongHo',
    });
  }

  Future<void> sayCondition({
    required String code,
    required String uid,
    required String text,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['phase'] != SonByeongHoPhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    await _gameRef(code).update({
      'lastCondition': trimmed,
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Future<void> foldFinger({
    required String code,
    required String uid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['phase'] != SonByeongHoPhase.playing.name) return;

    final fingersRaw = data['fingers'] as Map<String, dynamic>;
    final fingers = fingersRaw.map((key, value) => MapEntry(key, value as int));
    if (!fingers.containsKey(uid)) return;

    final current = fingers[uid]!;
    if (current <= 0) return;

    final next = current - 1;
    fingers[uid] = next;

    if (next <= 0) {
      await _gameRef(code).update({
        'fingers': fingers,
        'phase': SonByeongHoPhase.finished.name,
        'loserUid': uid,
      });
      return;
    }

    await _gameRef(code).update({'fingers': fingers});
  }

  Stream<SonByeongHoRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'sonByeongHo') return null;
      return SonByeongHoRound.fromMap(data);
    });
  }
}
