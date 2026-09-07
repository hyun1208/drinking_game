import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'default_missions.dart';
import 'roulette_round.dart';

const personOnlyPenaltyText = '당첨! 한 잔 마시기';

class RouletteRepository {
  RouletteRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;
  final Random _random = Random();

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  CollectionReference<Map<String, dynamic>> _historyRef(String code) =>
      _gameRef(code).collection('history');

  /// Each game/** delete costs 1 isMember() exists under rules; stay under batch limit 20 (N1).
  /// Keep in sync with test_rules/rules.test.js `MAX_DELETES_PER_RULES_BATCH` (AUDIT-2 C-3).
  static const _maxDeletesPerRulesBatch = 10;

  Future<void> _clearCollection(CollectionReference<Map<String, dynamic>> ref) async {
    final snapshot = await ref.get();
    for (var i = 0; i < snapshot.docs.length; i += _maxDeletesPerRulesBatch) {
      final end = i + _maxDeletesPerRulesBatch;
      final chunk = snapshot.docs.sublist(i, end > snapshot.docs.length ? snapshot.docs.length : end);
      final batch = _firestore.batch();
      for (final doc in chunk) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  Future<void> startGame({
    required String code,
    required int totalRounds,
    required RouletteMode mode,
    List<String>? missionPool,
  }) async {
    final pool = missionPool ?? defaultMissions;
    await _clearCollection(_historyRef(code));

    final batch = _firestore.batch();
    batch.set(_gameRef(code), {
      'gameType': 'roulette',
      'mode': mode.name,
      'roundIndex': 1,
      'totalRounds': totalRounds,
      'phase': RoulettePhase.idle.name,
      'missionPool': pool,
      'resultUid': null,
      'resultNickname': null,
      'resultMissionText': null,
    });
    batch.update(_roomRef(code), {
      'status': RoomStatus.playing.name,
      'selectedGameType': 'roulette',
    });
    await batch.commit();
  }

  Future<void> spin(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    if (!gameSnapshot.exists) return;
    final gameData = gameSnapshot.data()!;
    if (gameData['phase'] != RoulettePhase.idle.name) return;

    final mode = RouletteMode.values.byName(gameData['mode'] as String);
    final missionPool =
        (gameData['missionPool'] as List<dynamic>?)?.cast<String>() ?? defaultMissions;

    final participantsSnapshot = await _roomRef(code).collection('participants').get();
    final participants = participantsSnapshot.docs;
    final winner = participants[_random.nextInt(participants.length)];
    final winnerUid = winner.id;
    final winnerNickname = winner.data()['nickname'] as String;
    final missionText = mode == RouletteMode.personOnly
        ? personOnlyPenaltyText
        : missionPool[_random.nextInt(missionPool.length)];

    final batch = _firestore.batch();
    batch.update(_gameRef(code), {
      'phase': RoulettePhase.revealed.name,
      'resultUid': winnerUid,
      'resultNickname': winnerNickname,
      'resultMissionText': missionText,
    });
    batch.set(_historyRef(code).doc('${gameData['roundIndex']}'), {
      'roundIndex': gameData['roundIndex'],
      'results': [
        {'uid': winnerUid, 'nickname': winnerNickname, 'missionText': missionText},
      ],
      'completedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> startNextRound(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    final gameData = gameSnapshot.data()!;
    final nextRoundIndex = (gameData['roundIndex'] as int) + 1;

    await _gameRef(code).update({
      'roundIndex': nextRoundIndex,
      'phase': RoulettePhase.idle.name,
      'resultUid': null,
      'resultNickname': null,
      'resultMissionText': null,
    });
  }

  Stream<RouletteRound?> watchRouletteRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return RouletteRound.fromMap(snapshot.data()!);
    });
  }
}
