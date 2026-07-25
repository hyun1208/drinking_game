import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/game/default_missions.dart';
import 'package:drinking_game/src/game/game_round.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap parses a Firestore document map into a GameRound', () {
    final roundEndsAt = DateTime(2026, 1, 1, 12, 0, 20);
    final round = GameRound.fromMap({
      'gameType': 'cardDraw',
      'roundIndex': 2,
      'totalRounds': 3,
      'pickTimeLimitSec': 20,
      'allowDuplicateMissions': false,
      'phase': 'picking',
      'roundEndsAt': Timestamp.fromDate(roundEndsAt),
      'missionPool': ['한 잔 마시기'],
    });

    expect(round.gameType, 'cardDraw');
    expect(round.roundIndex, 2);
    expect(round.totalRounds, 3);
    expect(round.pickTimeLimitSec, 20);
    expect(round.allowDuplicateMissions, isFalse);
    expect(round.phase, GamePhase.picking);
    expect(round.roundEndsAt, roundEndsAt);
    expect(round.missionPool, ['한 잔 마시기']);
  });

  test('fromMap parses the revealed phase', () {
    final round = GameRound.fromMap({
      'gameType': 'cardDraw',
      'roundIndex': 1,
      'totalRounds': 1,
      'pickTimeLimitSec': 20,
      'allowDuplicateMissions': true,
      'phase': 'revealed',
      'roundEndsAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      'missionPool': ['한 잔 마시기'],
    });

    expect(round.phase, GamePhase.revealed);
  });

  test('fromMap defaults missionPool to defaultMissions when absent (legacy documents)', () {
    final round = GameRound.fromMap({
      'gameType': 'cardDraw',
      'roundIndex': 1,
      'totalRounds': 1,
      'pickTimeLimitSec': 20,
      'allowDuplicateMissions': true,
      'phase': 'picking',
      'roundEndsAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
    });

    expect(round.missionPool, defaultMissions);
  });
}
