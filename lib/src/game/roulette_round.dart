import 'default_missions.dart';

enum RouletteMode { personOnly, personAndMission }

enum RoulettePhase { idle, revealed }

class RouletteRound {
  const RouletteRound({
    required this.mode,
    required this.roundIndex,
    required this.totalRounds,
    required this.phase,
    required this.missionPool,
    required this.resultUid,
    required this.resultNickname,
    required this.resultMissionText,
  });

  final RouletteMode mode;
  final int roundIndex;
  final int totalRounds;
  final RoulettePhase phase;
  final List<String> missionPool;
  final String? resultUid;
  final String? resultNickname;
  final String? resultMissionText;

  factory RouletteRound.fromMap(Map<String, dynamic> map) {
    return RouletteRound(
      mode: RouletteMode.values.byName(map['mode'] as String),
      roundIndex: map['roundIndex'] as int,
      totalRounds: map['totalRounds'] as int,
      phase: RoulettePhase.values.byName(map['phase'] as String),
      missionPool: (map['missionPool'] as List<dynamic>?)?.cast<String>() ?? defaultMissions,
      resultUid: map['resultUid'] as String?,
      resultNickname: map['resultNickname'] as String?,
      resultMissionText: map['resultMissionText'] as String?,
    );
  }
}
