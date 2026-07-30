enum SubwayPhase { playing, finished }

class SubwayRound {
  const SubwayRound({
    required this.lineName,
    required this.usedStations,
    required this.currentTurnUid,
    required this.order,
    required this.phase,
    this.loserUid,
  });

  final String lineName;
  final List<String> usedStations;
  final String currentTurnUid;
  final List<String> order;
  final SubwayPhase phase;
  final String? loserUid;

  factory SubwayRound.fromMap(Map<String, dynamic> map) {
    return SubwayRound(
      lineName: map['lineName'] as String,
      usedStations: (map['usedStations'] as List<dynamic>).cast<String>(),
      currentTurnUid: map['currentTurnUid'] as String,
      order: (map['order'] as List<dynamic>).cast<String>(),
      phase: SubwayPhase.values.byName(map['phase'] as String),
      loserUid: map['loserUid'] as String?,
    );
  }
}
