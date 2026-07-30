import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'baskin31_round.dart';
import 'turn_order.dart';

class Baskin31Repository {
  Baskin31Repository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  Future<void> startGame({
    required String code,
    required int targetNumber,
    required int maxSay,
    required List<String> participantUids,
  }) async {
    final order = List<String>.from(participantUids);
    await _gameRef(code).set({
      'gameType': 'baskin31',
      'targetNumber': targetNumber,
      'maxSay': maxSay,
      'currentNumber': 0,
      'currentTurnUid': order.first,
      'order': order,
      'phase': Baskin31Phase.playing.name,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'baskin31',
    });
  }

  Future<void> sayNumbers({
    required String code,
    required String uid,
    required int count,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['phase'] != Baskin31Phase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final maxSay = data['maxSay'] as int;
    if (count < 1 || count > maxSay) return;

    final target = data['targetNumber'] as int;
    final current = data['currentNumber'] as int;
    final nextNumber = current + count;
    final order = (data['order'] as List<dynamic>).cast<String>();

    if (nextNumber >= target) {
      await _gameRef(code).update({
        'currentNumber': target,
        'phase': Baskin31Phase.finished.name,
        'loserUid': uid,
      });
      return;
    }

    await _gameRef(code).update({
      'currentNumber': nextNumber,
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Stream<Baskin31Round?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'baskin31') return null;
      return Baskin31Round.fromMap(data);
    });
  }
}
