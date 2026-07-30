import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'attendance_round.dart';
import 'turn_order.dart';

class AttendanceRepository {
  AttendanceRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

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
      'gameType': 'attendance',
      'order': order,
      'currentTurnUid': order.first,
      'phase': AttendancePhase.playing.name,
      'lastPointAtUid': null,
      'lastSayNameUid': null,
      'pendingResponseUid': null,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'attendance',
    });
  }

  Future<void> submitMove({
    required String code,
    required String uid,
    required String pointAtUid,
    required String sayNameUid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'attendance') return;
    if (data['phase'] != AttendancePhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    if (!order.contains(uid)) return;
    if (!order.contains(pointAtUid) || !order.contains(sayNameUid)) return;

    if (pointAtUid == sayNameUid) {
      await _gameRef(code).update({
        'phase': AttendancePhase.finished.name,
        'loserUid': uid,
        'lastPointAtUid': pointAtUid,
        'lastSayNameUid': sayNameUid,
        'pendingResponseUid': null,
      });
      return;
    }

    await _gameRef(code).update({
      'lastPointAtUid': pointAtUid,
      'lastSayNameUid': sayNameUid,
      'pendingResponseUid': sayNameUid,
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Future<void> respond({
    required String code,
    required String uid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'attendance') return;
    if (data['phase'] != AttendancePhase.playing.name) return;
    if (data['pendingResponseUid'] != uid) return;

    await _gameRef(code).update({
      'pendingResponseUid': null,
    });
  }

  Stream<AttendanceRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'attendance') return null;
      return AttendanceRound.fromMap(data);
    });
  }
}
