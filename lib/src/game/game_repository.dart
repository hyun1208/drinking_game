import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'card.dart';
import 'default_missions.dart';
import 'game_round.dart';
import 'round_result.dart';

class CardAlreadyPickedException implements Exception {
  CardAlreadyPickedException(this.cardId);

  final String cardId;

  @override
  String toString() => '이미 선택된 카드입니다: $cardId';
}

class ParticipantAlreadyPickedException implements Exception {
  ParticipantAlreadyPickedException(this.uid);

  final String uid;

  @override
  String toString() => '이미 카드를 선택하셨습니다: $uid';
}

class GameRepository {
  GameRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;
  final Random _random = Random();

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  CollectionReference<Map<String, dynamic>> _cardsRef(String code) =>
      _gameRef(code).collection('cards');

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

  List<String> _assignMissions({
    required int participantCount,
    required bool allowDuplicateMissions,
    required List<String> missionPool,
  }) {
    if (allowDuplicateMissions) {
      return [
        for (var i = 0; i < participantCount; i++)
          missionPool[_random.nextInt(missionPool.length)],
      ];
    }

    final shuffled = List<String>.from(missionPool)..shuffle(_random);
    final uniqueCount = participantCount < shuffled.length ? participantCount : shuffled.length;
    final missions = shuffled.take(uniqueCount).toList();
    for (var i = uniqueCount; i < participantCount; i++) {
      missions.add(noMissionText);
    }
    missions.shuffle(_random);
    return missions;
  }

  Future<void> _dealCards({
    required String code,
    required List<String> participantUids,
    required bool allowDuplicateMissions,
    required List<String> missionPool,
  }) async {
    await _clearCollection(_cardsRef(code));
    final missions = _assignMissions(
      participantCount: participantUids.length,
      allowDuplicateMissions: allowDuplicateMissions,
      missionPool: missionPool,
    );
    final batch = _firestore.batch();
    for (var i = 0; i < participantUids.length; i++) {
      batch.set(_cardsRef(code).doc(), {
        'designId': 'design${(i % 4) + 1}',
        'missionText': missions[i],
        'pickedByUid': null,
      });
    }
    await batch.commit();
  }

  Future<void> startGame({
    required String code,
    required int totalRounds,
    required int pickTimeLimitSec,
    required bool allowDuplicateMissions,
    List<String>? missionPool,
  }) async {
    final pool = missionPool ?? defaultMissions;
    final participantsSnapshot = await _roomRef(code).collection('participants').get();
    final participantUids = participantsSnapshot.docs.map((d) => d.id).toList();

    await _clearCollection(_historyRef(code));

    await _dealCards(
      code: code,
      participantUids: participantUids,
      allowDuplicateMissions: allowDuplicateMissions,
      missionPool: pool,
    );

    final batch = _firestore.batch();
    batch.set(_gameRef(code), {
      'gameType': 'cardDraw',
      'roundIndex': 1,
      'totalRounds': totalRounds,
      'pickTimeLimitSec': pickTimeLimitSec,
      'allowDuplicateMissions': allowDuplicateMissions,
      'missionPool': pool,
      'phase': GamePhase.picking.name,
      'roundEndsAt':
          Timestamp.fromDate(DateTime.now().add(Duration(seconds: pickTimeLimitSec))),
    });
    batch.update(_roomRef(code), {
      'status': RoomStatus.playing.name,
      'selectedGameType': 'cardDraw',
    });
    await batch.commit();
  }

  Future<void> pickCard({
    required String code,
    required String cardId,
    required String uid,
  }) async {
    final cardsSnapshot = await _cardsRef(code).get();
    final alreadyPickedByThisUid =
        cardsSnapshot.docs.any((doc) => doc.data()['pickedByUid'] == uid);
    if (alreadyPickedByThisUid) {
      throw ParticipantAlreadyPickedException(uid);
    }
    final targetCard = cardsSnapshot.docs.firstWhere((doc) => doc.id == cardId);
    if (targetCard.data()['pickedByUid'] != null) {
      throw CardAlreadyPickedException(cardId);
    }
    await _cardsRef(code).doc(cardId).update({'pickedByUid': uid});
  }

  Future<void> resolveRound(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    if (!gameSnapshot.exists) return;
    final gameData = gameSnapshot.data()!;
    if (gameData['phase'] != GamePhase.picking.name) return;

    final participantsSnapshot = await _roomRef(code).collection('participants').get();
    final cardsSnapshot = await _cardsRef(code).get();

    final pickedUids = <String>{
      for (final doc in cardsSnapshot.docs)
        if (doc.data()['pickedByUid'] != null) doc.data()['pickedByUid'] as String,
    };
    final unpickedParticipantUids = participantsSnapshot.docs
        .map((d) => d.id)
        .where((uid) => !pickedUids.contains(uid))
        .toList()
      ..shuffle(_random);
    final unpickedCardRefs = cardsSnapshot.docs
        .where((doc) => doc.data()['pickedByUid'] == null)
        .map((doc) => doc.reference)
        .toList()
      ..shuffle(_random);

    final assignBatch = _firestore.batch();
    for (var i = 0; i < unpickedParticipantUids.length && i < unpickedCardRefs.length; i++) {
      assignBatch.update(unpickedCardRefs[i], {'pickedByUid': unpickedParticipantUids[i]});
    }
    assignBatch.update(_gameRef(code), {'phase': GamePhase.revealed.name});
    await assignBatch.commit();

    final nicknameByUid = {
      for (final doc in participantsSnapshot.docs) doc.id: doc.data()['nickname'] as String,
    };
    final finalCardsSnapshot = await _cardsRef(code).get();
    final results = finalCardsSnapshot.docs
        .where((doc) => doc.data()['pickedByUid'] != null)
        .map((doc) {
      final pickedUid = doc.data()['pickedByUid'] as String;
      return {
        'uid': pickedUid,
        'nickname': nicknameByUid[pickedUid] ?? '',
        'missionText': doc.data()['missionText'] as String,
      };
    }).toList();

    await _historyRef(code).doc('${gameData['roundIndex']}').set({
      'roundIndex': gameData['roundIndex'],
      'results': results,
      'completedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> startNextRound(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    final gameData = gameSnapshot.data()!;
    final nextRoundIndex = (gameData['roundIndex'] as int) + 1;
    final pickTimeLimitSec = gameData['pickTimeLimitSec'] as int;
    final allowDuplicateMissions = gameData['allowDuplicateMissions'] as bool;
    final missionPool =
        (gameData['missionPool'] as List<dynamic>?)?.cast<String>() ?? defaultMissions;

    final participantsSnapshot = await _roomRef(code).collection('participants').get();
    final participantUids = participantsSnapshot.docs.map((d) => d.id).toList();

    await _dealCards(
      code: code,
      participantUids: participantUids,
      allowDuplicateMissions: allowDuplicateMissions,
      missionPool: missionPool,
    );

    await _gameRef(code).update({
      'roundIndex': nextRoundIndex,
      'phase': GamePhase.picking.name,
      'roundEndsAt':
          Timestamp.fromDate(DateTime.now().add(Duration(seconds: pickTimeLimitSec))),
    });
  }

  Stream<GameRound?> watchGameRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return GameRound.fromMap(snapshot.data()!);
    });
  }

  Stream<List<GameCard>> watchCards(String code) {
    return _cardsRef(code).snapshots().map(
          (snapshot) => snapshot.docs.map((doc) => GameCard.fromMap(doc.id, doc.data())).toList(),
        );
  }

  Stream<List<RoundResult>> watchHistory(String code) {
    return _historyRef(code).orderBy('roundIndex').snapshots().map(
          (snapshot) =>
              snapshot.docs.map((doc) => RoundResult.fromMap(doc.id, doc.data())).toList(),
        );
  }
}
