import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'card_up_down_round.dart';
import 'turn_order.dart';

typedef RandomInt = int Function(int max);

class CardUpDownRepository {
  CardUpDownRepository({
    required FirebaseFirestore firestore,
    RandomInt? randomInt,
  })  : _firestore = firestore,
        _randomInt = randomInt ?? Random().nextInt;

  final FirebaseFirestore _firestore;
  final RandomInt _randomInt;

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  int _randomRank({required int exclude}) {
    var next = _randomInt(13) + 1;
    while (next == exclude) {
      next = _randomInt(13) + 1;
    }
    return next;
  }

  Future<void> startGame({
    required String code,
    required List<String> participantUids,
  }) async {
    final order = List<String>.from(participantUids);
    await _gameRef(code).set({
      'gameType': 'cardUpDown',
      'phase': CardUpDownPhase.playing.name,
      'currentTurnUid': order.first,
      'order': order,
      'currentRank': _randomInt(13) + 1,
      'lastGuess': null,
      'lastDrawn': null,
      'loserUid': null,
      'resultCorrect': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'cardUpDown',
    });
  }

  Future<void> guess({
    required String code,
    required String uid,
    required bool isUp,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'cardUpDown') return;
    if (data['phase'] != CardUpDownPhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final currentRank = data['currentRank'] as int;
    final nextRank = _randomRank(exclude: currentRank);
    final isCorrect =
        isUp ? nextRank > currentRank : nextRank < currentRank;
    final order = (data['order'] as List<dynamic>).cast<String>();

    if (!isCorrect) {
      await _gameRef(code).update({
        'lastGuess': isUp,
        'lastDrawn': nextRank,
        'resultCorrect': false,
        'phase': CardUpDownPhase.finished.name,
        'loserUid': uid,
      });
      return;
    }

    await _gameRef(code).update({
      'currentRank': nextRank,
      'lastGuess': isUp,
      'lastDrawn': nextRank,
      'resultCorrect': true,
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Stream<CardUpDownRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'cardUpDown') return null;
      return CardUpDownRound.fromMap(data);
    });
  }
}
