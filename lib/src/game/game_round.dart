import 'package:cloud_firestore/cloud_firestore.dart';

import 'default_missions.dart';

enum GamePhase { picking, revealed }

class GameRound {
  const GameRound({
    required this.gameType,
    required this.roundIndex,
    required this.totalRounds,
    required this.pickTimeLimitSec,
    required this.allowDuplicateMissions,
    required this.phase,
    required this.roundEndsAt,
    required this.missionPool,
  });

  final String gameType;
  final int roundIndex;
  final int totalRounds;
  final int pickTimeLimitSec;
  final bool allowDuplicateMissions;
  final GamePhase phase;
  final DateTime roundEndsAt;
  final List<String> missionPool;

  factory GameRound.fromMap(Map<String, dynamic> map) {
    return GameRound(
      gameType: map['gameType'] as String,
      roundIndex: map['roundIndex'] as int,
      totalRounds: map['totalRounds'] as int,
      pickTimeLimitSec: map['pickTimeLimitSec'] as int,
      allowDuplicateMissions: map['allowDuplicateMissions'] as bool,
      phase: GamePhase.values.byName(map['phase'] as String),
      roundEndsAt: (map['roundEndsAt'] as Timestamp).toDate(),
      missionPool: (map['missionPool'] as List<dynamic>?)?.cast<String>() ?? defaultMissions,
    );
  }
}
