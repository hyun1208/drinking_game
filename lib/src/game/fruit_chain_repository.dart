import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'default_fruit_chain.dart';
import 'fruit_chain_round.dart';
import 'turn_order.dart';

class FruitChainRepository {
  FruitChainRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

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
      'gameType': 'fruitChain',
      'phase': FruitChainPhase.playing.name,
      'chain': <String>[],
      'currentTurnUid': order.first,
      'order': order,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'fruitChain',
    });
  }

  Future<void> submitNext({
    required String code,
    required String uid,
    required String text,
  }) async {
    final word = text.trim();
    if (word.isEmpty) return;

    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'fruitChain') return;
    if (data['phase'] != FruitChainPhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    final chain = (data['chain'] as List<dynamic>).cast<String>();
    final isValidWord = defaultFruitWords.contains(word);
    final isDuplicate = chain.contains(word);
    if (!isValidWord || isDuplicate) {
      await _gameRef(code).update({
        'phase': FruitChainPhase.finished.name,
        'loserUid': uid,
      });
      return;
    }

    final order = (data['order'] as List<dynamic>).cast<String>();
    await _gameRef(code).update({
      'chain': [...chain, word],
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Stream<FruitChainRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'fruitChain') return null;
      return FruitChainRound.fromMap(data);
    });
  }
}
