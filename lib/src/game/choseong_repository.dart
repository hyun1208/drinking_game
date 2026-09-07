import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'choseong_round.dart';
import 'default_choseong_words.dart';
import 'round_result.dart';

const choseongPenaltyText = '초성 실패! 한 잔 마시기';

class ChoseongRepository {
  ChoseongRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;
  final Random _random = Random();

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  CollectionReference<Map<String, dynamic>> _guessesRef(String code) =>
      _gameRef(code).collection('guesses');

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
    required int guessTimeLimitSec,
    List<String>? wordPool,
  }) async {
    final pool = wordPool ?? defaultChoseongWords;
    final word = pool[_random.nextInt(pool.length)];

    await _clearCollection(_historyRef(code));
    await _clearCollection(_guessesRef(code));

    final batch = _firestore.batch();
    batch.set(_gameRef(code), {
      'gameType': 'choseong',
      'roundIndex': 1,
      'totalRounds': totalRounds,
      'guessTimeLimitSec': guessTimeLimitSec,
      'phase': ChoseongPhase.guessing.name,
      'word': word,
      'wordPool': pool,
      'roundEndsAt':
          Timestamp.fromDate(DateTime.now().add(Duration(seconds: guessTimeLimitSec))),
    });
    batch.update(_roomRef(code), {
      'status': RoomStatus.playing.name,
      'selectedGameType': 'choseong',
    });
    await batch.commit();
  }

  Future<bool> submitGuess({
    required String code,
    required String uid,
    required String guessText,
  }) async {
    final gameSnapshot = await _gameRef(code).get();
    if (!gameSnapshot.exists) return false;
    final gameData = gameSnapshot.data()!;
    if (gameData['phase'] != ChoseongPhase.guessing.name) return false;

    final actualWord = gameData['word'] as String;
    final isCorrect = guessText.trim() == actualWord;
    if (isCorrect) {
      await _guessesRef(code).doc(uid).set({'solved': true});
    }
    return isCorrect;
  }

  Future<void> resolveRound(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    if (!gameSnapshot.exists) return;
    final gameData = gameSnapshot.data()!;
    if (gameData['phase'] != ChoseongPhase.guessing.name) return;

    final participantsSnapshot = await _roomRef(code).collection('participants').get();
    final guessesSnapshot = await _guessesRef(code).get();
    final solvedUids = guessesSnapshot.docs.map((d) => d.id).toSet();

    final nicknameByUid = {
      for (final doc in participantsSnapshot.docs) doc.id: doc.data()['nickname'] as String,
    };
    final results = [
      for (final doc in participantsSnapshot.docs)
        if (!solvedUids.contains(doc.id))
          {
            'uid': doc.id,
            'nickname': nicknameByUid[doc.id] ?? '',
            'missionText': choseongPenaltyText,
          },
    ];

    final batch = _firestore.batch();
    batch.update(_gameRef(code), {'phase': ChoseongPhase.revealed.name});
    batch.set(_historyRef(code).doc('${gameData['roundIndex']}'), {
      'roundIndex': gameData['roundIndex'],
      'results': results,
      'completedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> startNextRound(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    final gameData = gameSnapshot.data()!;
    final nextRoundIndex = (gameData['roundIndex'] as int) + 1;
    final guessTimeLimitSec = gameData['guessTimeLimitSec'] as int;
    final wordPool =
        (gameData['wordPool'] as List<dynamic>?)?.cast<String>() ?? defaultChoseongWords;

    await _clearCollection(_guessesRef(code));
    final word = wordPool[_random.nextInt(wordPool.length)];

    await _gameRef(code).update({
      'roundIndex': nextRoundIndex,
      'phase': ChoseongPhase.guessing.name,
      'word': word,
      'roundEndsAt':
          Timestamp.fromDate(DateTime.now().add(Duration(seconds: guessTimeLimitSec))),
    });
  }

  Stream<ChoseongRound?> watchChoseongRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return ChoseongRound.fromMap(snapshot.data()!);
    });
  }

  Stream<Set<String>> watchSolvedUids(String code) {
    return _guessesRef(code)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((d) => d.id).toSet());
  }

  Stream<List<RoundResult>> watchHistory(String code) {
    return _historyRef(code).orderBy('roundIndex').snapshots().map(
          (snapshot) =>
              snapshot.docs.map((doc) => RoundResult.fromMap(doc.id, doc.data())).toList(),
        );
  }
}
