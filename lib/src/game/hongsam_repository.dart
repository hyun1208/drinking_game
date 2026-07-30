import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'hongsam_round.dart';

class HongsamRepository {
  HongsamRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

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
      'gameType': 'hongsam',
      'order': order,
      'currentTurnUid': order.first,
      'phase': HongsamPhase.picking.name,
      'step': 0,
      'expectedResponder': null,
      'nextExpected': null,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'hongsam',
    });
  }

  Future<void> confirmTargets({
    required String code,
    required String uid,
    required String first,
    required String second,
  }) async {
    if (first == second) return;

    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'hongsam') return;
    if (data['phase'] != HongsamPhase.picking.name) return;
    if (data['currentTurnUid'] != uid) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    if (!order.contains(first) || !order.contains(second)) return;

    await _gameRef(code).update({
      'phase': HongsamPhase.responding.name,
      'expectedResponder': first,
      'nextExpected': second,
      'step': 0,
    });
  }

  Future<void> respond({
    required String code,
    required String uid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'hongsam') return;
    if (data['phase'] != HongsamPhase.responding.name) return;

    final expectedResponder = data['expectedResponder'] as String?;
    if (expectedResponder == null) return;

    if (uid != expectedResponder) {
      await _gameRef(code).update({
        'phase': HongsamPhase.finished.name,
        'loserUid': uid,
      });
      return;
    }

    final step = (data['step'] as int? ?? 0) + 1;
    final nextExpected = data['nextExpected'] as String?;

    if (step == 1 && nextExpected != null) {
      await _gameRef(code).update({
        'step': step,
        'expectedResponder': nextExpected,
      });
      return;
    }

    if (nextExpected == null) return;

    await _gameRef(code).update({
      'phase': HongsamPhase.picking.name,
      'currentTurnUid': nextExpected,
      'step': 0,
      'expectedResponder': null,
      'nextExpected': null,
    });
  }

  Stream<HongsamRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'hongsam') return null;
      return HongsamRound.fromMap(data);
    });
  }
}
