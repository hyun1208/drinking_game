import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'strawberry_round.dart';
import 'turn_order.dart';

class StrawberryRepository {
  StrawberryRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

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
      'gameType': 'strawberry',
      'order': order,
      'currentTurnUid': order.first,
      'requiredCount': 1,
      'tapCount': 0,
      'phase': StrawberryPhase.playing.name,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'strawberry',
    });
  }

  Future<void> tapStrawberry({
    required String code,
    required String uid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'strawberry') return;
    if (data['phase'] != StrawberryPhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    if (!order.contains(uid)) return;

    final tapCount = (data['tapCount'] as int? ?? 0) + 1;
    await _gameRef(code).update({'tapCount': tapCount});
  }

  Future<void> finishTurn({
    required String code,
    required String uid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'strawberry') return;
    if (data['phase'] != StrawberryPhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    if (!order.contains(uid)) return;

    final requiredCount = data['requiredCount'] as int;
    final tapCount = data['tapCount'] as int? ?? 0;

    if (tapCount != requiredCount) {
      await _gameRef(code).update({
        'phase': StrawberryPhase.finished.name,
        'loserUid': uid,
      });
      return;
    }

    final nextRequiredCount = requiredCount >= 8 ? 1 : requiredCount + 1;
    await _gameRef(code).update({
      'tapCount': 0,
      'requiredCount': nextRequiredCount,
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Stream<StrawberryRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'strawberry') return null;
      return StrawberryRound.fromMap(data);
    });
  }
}
