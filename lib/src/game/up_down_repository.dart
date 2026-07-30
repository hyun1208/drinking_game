import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'turn_order.dart';
import 'up_down_round.dart';

class UpDownRepository {
  UpDownRepository({required FirebaseFirestore firestore, Random? random})
      : _firestore = firestore,
        _random = random ?? Random();

  final FirebaseFirestore _firestore;
  final Random _random;

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  Future<void> startGame({
    required String code,
    required int min,
    required int max,
    required List<String> participantUids,
    required UpDownPenaltyMode penaltyMode,
  }) async {
    final order = List<String>.from(participantUids);
    final secretNumber = min + _random.nextInt(max - min + 1);
    await _gameRef(code).set({
      'gameType': 'upDown',
      'min': min,
      'max': max,
      'secretNumber': secretNumber,
      'low': min,
      'high': max,
      'currentTurnUid': order.first,
      'order': order,
      'phase': UpDownPhase.playing.name,
      'penaltyMode': penaltyMode.name,
      'lastGuess': null,
      'lastHint': null,
      'penaltyUids': <String>[],
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'upDown',
    });
  }

  Future<void> guess({
    required String code,
    required String uid,
    required int value,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['phase'] != UpDownPhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final secretNumber = data['secretNumber'] as int;
    final low = data['low'] as int;
    final high = data['high'] as int;
    if (value < low || value > high) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    final penaltyMode = UpDownPenaltyMode.values.byName(data['penaltyMode'] as String);

    if (value == secretNumber) {
      final penaltyUids = penaltyMode == UpDownPenaltyMode.answerer
          ? [uid]
          : neighborUids(order: order, uid: uid);
      await _gameRef(code).update({
        'phase': UpDownPhase.finished.name,
        'lastGuess': value,
        'lastHint': 'correct',
        'penaltyUids': penaltyUids,
      });
      return;
    }

    if (value < secretNumber) {
      await _gameRef(code).update({
        'lastGuess': value,
        'lastHint': 'up',
        'low': value + 1,
        'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
      });
      return;
    }

    await _gameRef(code).update({
      'lastGuess': value,
      'lastHint': 'down',
      'high': value - 1,
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Stream<UpDownRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'upDown') return null;
      return UpDownRound.fromMap(data);
    });
  }
}
