import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'dj_chain_round.dart';
import 'turn_order.dart';

class DjChainRepository {
  DjChainRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  Future<void> startGame({
    required String code,
    required String artistName,
    required List<String> participantUids,
  }) async {
    final order = List<String>.from(participantUids);
    await _gameRef(code).set({
      'gameType': 'djChain',
      'phase': DjChainPhase.playing.name,
      'artistName': artistName.trim(),
      'usedTitles': <String>[],
      'currentTurnUid': order.first,
      'order': order,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'djChain',
    });
  }

  Future<void> submitTitle({
    required String code,
    required String uid,
    required String title,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;

    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'djChain') return;
    if (data['phase'] != DjChainPhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final usedTitles = (data['usedTitles'] as List<dynamic>).cast<String>();
    final normalized = trimmed.toLowerCase();
    final isDuplicate = usedTitles.any((t) => t.toLowerCase() == normalized);
    if (isDuplicate) {
      await _gameRef(code).update({
        'phase': DjChainPhase.finished.name,
        'loserUid': uid,
      });
      return;
    }

    final order = (data['order'] as List<dynamic>).cast<String>();
    await _gameRef(code).update({
      'usedTitles': [...usedTitles, trimmed],
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Stream<DjChainRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'djChain') return null;
      return DjChainRound.fromMap(data);
    });
  }
}
