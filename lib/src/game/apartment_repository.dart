import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'apartment_round.dart';
import 'turn_order.dart';

class ApartmentRepository {
  ApartmentRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  Future<void> startGame({
    required String code,
    required int targetFloor,
    required List<String> participantUids,
  }) async {
    final order = List<String>.from(participantUids);
    await _gameRef(code).set({
      'gameType': 'apartment',
      'targetFloor': targetFloor,
      'stackCount': 0,
      'currentTurnUid': order.first,
      'order': order,
      'phase': ApartmentPhase.playing.name,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'apartment',
    });
  }

  Future<void> raiseHand({
    required String code,
    required String uid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['phase'] != ApartmentPhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final targetFloor = data['targetFloor'] as int;
    final stackCount = (data['stackCount'] as int) + 1;
    final order = (data['order'] as List<dynamic>).cast<String>();

    if (stackCount == targetFloor) {
      await _gameRef(code).update({
        'stackCount': stackCount,
        'phase': ApartmentPhase.finished.name,
        'loserUid': uid,
      });
      return;
    }

    await _gameRef(code).update({
      'stackCount': stackCount,
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Stream<ApartmentRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'apartment') return null;
      return ApartmentRound.fromMap(data);
    });
  }
}
