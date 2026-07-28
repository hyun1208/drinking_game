import 'package:cloud_firestore/cloud_firestore.dart';

import 'default_choseong_words.dart';

enum ChoseongPhase { guessing, revealed }

class ChoseongRound {
  const ChoseongRound({
    required this.roundIndex,
    required this.totalRounds,
    required this.guessTimeLimitSec,
    required this.phase,
    required this.word,
    required this.roundEndsAt,
    required this.wordPool,
  });

  final int roundIndex;
  final int totalRounds;
  final int guessTimeLimitSec;
  final ChoseongPhase phase;
  final String word;
  final DateTime roundEndsAt;
  final List<String> wordPool;

  factory ChoseongRound.fromMap(Map<String, dynamic> map) {
    return ChoseongRound(
      roundIndex: map['roundIndex'] as int,
      totalRounds: map['totalRounds'] as int,
      guessTimeLimitSec: map['guessTimeLimitSec'] as int,
      phase: ChoseongPhase.values.byName(map['phase'] as String),
      word: map['word'] as String,
      roundEndsAt: (map['roundEndsAt'] as Timestamp).toDate(),
      wordPool: (map['wordPool'] as List<dynamic>?)?.cast<String>() ?? defaultChoseongWords,
    );
  }
}
