import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'mandu_round.dart';

String nextActiveTurnUid({
  required List<String> order,
  required String currentUid,
  required Map<String, bool> active,
}) {
  if (order.isEmpty) return currentUid;

  final startIndex = order.indexOf(currentUid);
  if (startIndex < 0) {
    for (final uid in order) {
      if (active[uid] == true) return uid;
    }
    return currentUid;
  }

  for (var i = 1; i <= order.length; i++) {
    final uid = order[(startIndex + i) % order.length];
    if (active[uid] == true) return uid;
  }
  return currentUid;
}

class ManduRepository {
  ManduRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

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
    final active = {for (final uid in order) uid: true};

    await _gameRef(code).set({
      'gameType': 'mandu',
      'total': 0,
      'currentTurnUid': order.first,
      'order': order,
      'active': active,
      'phase': ManduPhase.playing.name,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'mandu',
    });
  }

  Future<void> playFinger({
    required String code,
    required String uid,
    required int value,
  }) async {
    if (!manduFingerValues.contains(value)) return;

    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'mandu') return;
    if (data['phase'] != ManduPhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    if (!order.contains(uid)) return;

    final activeRaw = data['active'] as Map<String, dynamic>? ?? {};
    final active = activeRaw.map((key, value) => MapEntry(key, value as bool));
    if (active[uid] != true) return;

    final total = (data['total'] as int? ?? 0) + value;

    if (total > 0 && total % 10 == 0) {
      active[uid] = false;
    }

    final remaining = order.where((id) => active[id] == true).toList();
    if (remaining.length <= 1) {
      await _gameRef(code).update({
        'total': total,
        'active': active,
        'phase': ManduPhase.finished.name,
        'loserUid': remaining.isEmpty ? uid : remaining.first,
      });
      return;
    }

    await _gameRef(code).update({
      'total': total,
      'active': active,
      'currentTurnUid': nextActiveTurnUid(order: order, currentUid: uid, active: active),
    });
  }

  Stream<ManduRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'mandu') return null;
      return ManduRound.fromMap(data);
    });
  }
}
