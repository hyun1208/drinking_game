import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'catch_mouse_round.dart';
import 'turn_order.dart';

class CatchMouseRepository {
  CatchMouseRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  Future<void> startGame({
    required String code,
    required List<String> participantUids,
    int targetCount = 3,
  }) async {
    final order = List<String>.from(participantUids);
    await _gameRef(code).set({
      'gameType': 'catchMouse',
      'targetCount': targetCount,
      'catchCount': 0,
      'currentTurnUid': order.first,
      'order': order,
      'phase': CatchMousePhase.playing.name,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'catchMouse',
    });
  }

  Future<void> sayCatch({
    required String code,
    required String uid,
    required bool caught,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['phase'] != CatchMousePhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    final targetCount = data['targetCount'] as int;
    final catchCount = data['catchCount'] as int;

    if (caught) {
      final nextCatchCount = catchCount + 1;
      if (nextCatchCount >= targetCount) {
        await _gameRef(code).update({
          'catchCount': targetCount,
          'phase': CatchMousePhase.finished.name,
          'loserUid': uid,
        });
        return;
      }

      await _gameRef(code).update({
        'catchCount': nextCatchCount,
        'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
      });
      return;
    }

    await _gameRef(code).update({
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Stream<CatchMouseRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'catchMouse') return null;
      return CatchMouseRound.fromMap(data);
    });
  }
}
