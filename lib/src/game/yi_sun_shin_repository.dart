import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'turn_order.dart';
import 'yi_sun_shin_round.dart';

typedef CoinFlip = String Function();

class YiSunShinRepository {
  YiSunShinRepository({
    required FirebaseFirestore firestore,
    Random? random,
    CoinFlip? coinFlip,
  })  : _firestore = firestore,
        _flip = coinFlip ?? _defaultCoinFlip(random);

  final FirebaseFirestore _firestore;
  final CoinFlip _flip;

  static CoinFlip _defaultCoinFlip(Random? random) {
    return () => ((random ?? Random()).nextBool() ? 'heads' : 'tails');
  }

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  Future<void> startGame({
    required String code,
    required int maxFills,
    required List<String> participantUids,
  }) async {
    final order = List<String>.from(participantUids);
    await _gameRef(code).set({
      'gameType': 'yiSunShin',
      'maxFills': maxFills,
      'fillLevel': 0,
      'currentTurnUid': order.first,
      'order': order,
      'phase': YiSunShinPhase.playing.name,
      'lastFlip': null,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'yiSunShin',
    });
  }

  Future<void> flipCoin({
    required String code,
    required String uid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['phase'] != YiSunShinPhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final flip = _flip();
    final maxFills = data['maxFills'] as int;
    final fillLevel = data['fillLevel'] as int;
    final order = (data['order'] as List<dynamic>).cast<String>();

    if (flip == 'heads') {
      final nextFillLevel = fillLevel + 1;
      if (nextFillLevel >= maxFills) {
        await _gameRef(code).update({
          'lastFlip': flip,
          'fillLevel': maxFills,
          'phase': YiSunShinPhase.finished.name,
          'loserUid': uid,
        });
        return;
      }

      await _gameRef(code).update({
        'lastFlip': flip,
        'fillLevel': nextFillLevel,
      });
      return;
    }

    await _gameRef(code).update({
      'lastFlip': flip,
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Stream<YiSunShinRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'yiSunShin') return null;
      return YiSunShinRound.fromMap(data);
    });
  }
}
