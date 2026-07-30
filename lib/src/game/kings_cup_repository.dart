import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'kings_cup_round.dart';
import 'kings_cup_rules.dart';
import 'turn_order.dart';

class KingsCupRepository {
  KingsCupRepository({required FirebaseFirestore firestore, Random? random})
      : _firestore = firestore,
        _random = random ?? Random();

  final FirebaseFirestore _firestore;
  final Random _random;

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  List<String> _buildShuffledDeck() {
    final deck = <String>[];
    for (var i = 0; i < 4; i++) {
      deck.addAll(kingsCupRanks);
    }
    deck.shuffle(_random);
    return deck;
  }

  Future<void> startGame({
    required String code,
    required List<String> participantUids,
  }) async {
    final order = List<String>.from(participantUids);
    await _gameRef(code).set({
      'gameType': 'kingsCup',
      'phase': KingsCupPhase.playing.name,
      'currentTurnUid': order.first,
      'order': order,
      'deck': _buildShuffledDeck(),
      'kingCount': 0,
      'lastCard': null,
      'lastRule': null,
      'loserUid': null,
    });
    await _roomRef(code).update({
      'status': RoomStatus.playing.name,
      'selectedGameType': 'kingsCup',
    });
  }

  Future<void> drawCard({
    required String code,
    required String uid,
  }) async {
    final snapshot = await _gameRef(code).get();
    if (!snapshot.exists) return;
    final data = snapshot.data()!;
    if (data['gameType'] != 'kingsCup') return;
    if (data['phase'] != KingsCupPhase.playing.name) return;
    if (data['currentTurnUid'] != uid) return;

    var deck = (data['deck'] as List<dynamic>).cast<String>();
    if (deck.isEmpty) {
      deck = _buildShuffledDeck();
    }

    final card = deck.removeLast();
    final rule = kingsCupRules[card] ?? '';
    var kingCount = data['kingCount'] as int;
    final order = (data['order'] as List<dynamic>).cast<String>();

    if (card == 'K') {
      kingCount++;
    }

    if (card == 'K' && kingCount == 4) {
      await _gameRef(code).update({
        'deck': deck,
        'lastCard': card,
        'lastRule': rule,
        'kingCount': kingCount,
        'phase': KingsCupPhase.finished.name,
        'loserUid': uid,
      });
      return;
    }

    await _gameRef(code).update({
      'deck': deck,
      'lastCard': card,
      'lastRule': rule,
      'kingCount': kingCount,
      'currentTurnUid': nextTurnUid(order: order, currentUid: uid),
    });
  }

  Stream<KingsCupRound?> watchRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data()!;
      if (data['gameType'] != 'kingsCup') return null;
      return KingsCupRound.fromMap(data);
    });
  }
}
