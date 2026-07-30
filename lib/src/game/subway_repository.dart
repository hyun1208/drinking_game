import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'default_subway_stations.dart';
import 'subway_round.dart';
import 'turn_order.dart';

class SubwayRepository {
  SubwayRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  Future<void> startGame({
    required String code,
    required String lineName,
    required List<String> participantUids,
  }) async {
    final order = List<String>.from(participantUids);
    await _gameRef(code).set({
      'gameType': 'subway',
      'lineName': lineName,
      'usedStations': <String>[],
      'currentTurnUid': order.first,
      'order': order,
      'phase': SubwayPhase.playing.name,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'subway',
    });
  }

  Future<void> submitStation({
    required String code,
    required String uid,
    required String stationName,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['phase'] != SubwayPhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final lineName = data['lineName'] as String;
    final trimmed = stationName.trim();
    final used = (data['usedStations'] as List<dynamic>).cast<String>();
    final validStations = defaultSubwayStations[lineName] ?? const <String>[];
    String? matched;
    for (final station in validStations) {
      if (station.toLowerCase() == trimmed.toLowerCase()) {
        matched = station;
        break;
      }
    }
    final alreadyUsed =
        used.any((s) => s.toLowerCase() == trimmed.toLowerCase());

    if (matched == null || alreadyUsed) {
      await _gameRef(code).update({
        'phase': SubwayPhase.finished.name,
        'loserUid': uid,
      });
      return;
    }

    final order = (data['order'] as List<dynamic>).cast<String>();
    await _gameRef(code).update({
      'usedStations': [...used, matched],
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Stream<SubwayRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'subway') return null;
      return SubwayRound.fromMap(data);
    });
  }
}
