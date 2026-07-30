enum ApartmentPhase { playing, finished }

class ApartmentRound {
  const ApartmentRound({
    required this.targetFloor,
    required this.stackCount,
    required this.currentTurnUid,
    required this.order,
    required this.phase,
    this.loserUid,
  });

  final int targetFloor;
  final int stackCount;
  final String currentTurnUid;
  final List<String> order;
  final ApartmentPhase phase;
  final String? loserUid;

  factory ApartmentRound.fromMap(Map<String, dynamic> map) {
    return ApartmentRound(
      targetFloor: map['targetFloor'] as int,
      stackCount: map['stackCount'] as int,
      currentTurnUid: map['currentTurnUid'] as String,
      order: (map['order'] as List<dynamic>).cast<String>(),
      phase: ApartmentPhase.values.byName(map['phase'] as String),
      loserUid: map['loserUid'] as String?,
    );
  }
}
