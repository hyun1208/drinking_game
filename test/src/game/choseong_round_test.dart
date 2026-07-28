import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/game/choseong_round.dart';
import 'package:drinking_game/src/game/default_choseong_words.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap parses a Firestore document map into a ChoseongRound', () {
    final roundEndsAt = DateTime(2026, 1, 1, 12, 0, 20);
    final round = ChoseongRound.fromMap({
      'roundIndex': 2,
      'totalRounds': 3,
      'guessTimeLimitSec': 20,
      'phase': 'guessing',
      'word': '사과',
      'roundEndsAt': Timestamp.fromDate(roundEndsAt),
      'wordPool': ['사과'],
    });

    expect(round.roundIndex, 2);
    expect(round.totalRounds, 3);
    expect(round.guessTimeLimitSec, 20);
    expect(round.phase, ChoseongPhase.guessing);
    expect(round.word, '사과');
    expect(round.roundEndsAt, roundEndsAt);
    expect(round.wordPool, ['사과']);
  });

  test('fromMap parses the revealed phase', () {
    final round = ChoseongRound.fromMap({
      'roundIndex': 1,
      'totalRounds': 1,
      'guessTimeLimitSec': 20,
      'phase': 'revealed',
      'word': '사과',
      'roundEndsAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      'wordPool': ['사과'],
    });

    expect(round.phase, ChoseongPhase.revealed);
  });

  test('fromMap defaults wordPool to defaultChoseongWords when absent (legacy documents)', () {
    final round = ChoseongRound.fromMap({
      'roundIndex': 1,
      'totalRounds': 1,
      'guessTimeLimitSec': 20,
      'phase': 'guessing',
      'word': '사과',
      'roundEndsAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
    });

    expect(round.wordPool, defaultChoseongWords);
  });
}
