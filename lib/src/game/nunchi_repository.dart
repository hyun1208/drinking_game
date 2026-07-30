import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'nunchi_round.dart';

class NunchiRepository {
  NunchiRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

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
      'gameType': 'nunchi',
      'order': order,
      'currentNumber': 0,
      'stood': <String>[],
      'claims': <String, String>{},
      'phase': NunchiPhase.playing.name,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'nunchi',
    });
  }

  Future<void> claimNext({
    required String code,
    required String uid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'nunchi') return;
    if (data['phase'] != NunchiPhase.playing.name) return;

    final order = (data['order'] as List<dynamic>).cast<String>();
    if (!order.contains(uid)) return;

    final stood = (data['stood'] as List<dynamic>? ?? []).cast<String>().toList();
    if (stood.contains(uid)) return;

    final nextNumber = (data['currentNumber'] as int) + 1;
    final claimsRaw = data['claims'] as Map<String, dynamic>? ?? {};
    final claims = Map<String, dynamic>.from(claimsRaw);
    claims['$nextNumber'] = uid;
    stood.add(uid);

    final updates = <String, dynamic>{
      'currentNumber': nextNumber,
      'stood': stood,
      'claims': claims,
    };

    if (stood.length == order.length - 1) {
      final loserUid = order.firstWhere((u) => !stood.contains(u));
      updates['phase'] = NunchiPhase.finished.name;
      updates['loserUid'] = loserUid;
    }

    await _gameRef(code).update(updates);
  }

  Stream<NunchiRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'nunchi') return null;
      return NunchiRound.fromMap(data);
    });
  }
}
