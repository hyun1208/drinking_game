import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'bunny_round.dart';
import 'turn_order.dart';

class BunnyRepository {
  BunnyRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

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
    await _gameRef(code).set({
      'gameType': 'bunny',
      'order': order,
      'currentTurnUid': order.first,
      'targetUid': null,
      'acked': <String>[],
      'phase': BunnyPhase.pointing.name,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'bunny',
    });
  }

  Future<void> setTarget({
    required String code,
    required String uid,
    required String targetUid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'bunny') return;
    if (data['phase'] != BunnyPhase.pointing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    if (!order.contains(uid) || !order.contains(targetUid)) return;

    if (targetUid == uid) {
      await _gameRef(code).update({
        'phase': BunnyPhase.finished.name,
        'loserUid': uid,
      });
      return;
    }

    await _gameRef(code).update({
      'targetUid': targetUid,
      'acked': <String>[],
      'phase': BunnyPhase.waitingSides.name,
    });
  }

  Future<void> acknowledgeCarrot({
    required String code,
    required String uid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'bunny') return;
    if (data['phase'] != BunnyPhase.waitingSides.name) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    if (!order.contains(uid)) return;

    final targetUid = data['targetUid'] as String?;
    if (targetUid == null) return;

    final neighbors = neighborUids(order: order, uid: targetUid);
    if (!neighbors.contains(uid)) {
      await _gameRef(code).update({
        'phase': BunnyPhase.finished.name,
        'loserUid': uid,
      });
      return;
    }

    final acked = (data['acked'] as List<dynamic>? ?? []).cast<String>().toList();
    if (acked.contains(uid)) return;
    acked.add(uid);

    if (neighbors.every(acked.contains)) {
      final callerUid = data['currentTurnUid'] as String;
      await _gameRef(code).update({
        'targetUid': null,
        'acked': <String>[],
        'phase': BunnyPhase.pointing.name,
        'currentTurnUid': nextTurnUid(order: order, currentUid: callerUid),
      });
      return;
    }

    await _gameRef(code).update({'acked': acked});
  }

  Stream<BunnyRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'bunny') return null;
      return BunnyRound.fromMap(data);
    });
  }
}
