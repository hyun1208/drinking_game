import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'game_of_death_round.dart';

class GameOfDeathRepository {
  GameOfDeathRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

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
      'gameType': 'gameOfDeath',
      'phase': GameOfDeathPhase.pointing.name,
      'order': order,
      'points': <String, String>{},
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'gameOfDeath',
    });
  }

  Future<void> setPoint({
    required String code,
    required String uid,
    required String targetUid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'gameOfDeath') return;
    if (data['phase'] != GameOfDeathPhase.pointing.name) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    if (!order.contains(uid) || !order.contains(targetUid)) return;

    final pointsRaw = data['points'] as Map<String, dynamic>? ?? {};
    final points = pointsRaw.map((key, value) => MapEntry(key, value as String));
    points[uid] = targetUid;

    final allPointed = order.every(points.containsKey);
    await _gameRef(code).update({
      'points': points,
      if (allPointed) 'phase': GameOfDeathPhase.ready.name,
    });
  }

  Future<void> resolve({
    required String code,
    required String startUid,
    required int count,
  }) async {
    if (count < 1) return;

    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'gameOfDeath') return;
    if (data['phase'] != GameOfDeathPhase.ready.name) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    if (!order.contains(startUid)) return;

    final pointsRaw = data['points'] as Map<String, dynamic>? ?? {};
    final points = pointsRaw.map((key, value) => MapEntry(key, value as String));
    if (!order.every(points.containsKey)) return;

    final loserUid = computeGameOfDeathLoser(
      points: points,
      startUid: startUid,
      count: count,
    );
    if (loserUid == null) return;

    await _gameRef(code).update({
      'phase': GameOfDeathPhase.finished.name,
      'loserUid': loserUid,
    });
  }

  Stream<GameOfDeathRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'gameOfDeath') return null;
      return GameOfDeathRound.fromMap(data);
    });
  }
}
