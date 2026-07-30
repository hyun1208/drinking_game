enum SonByeongHoPhase { playing, finished }

class SonByeongHoRound {
  const SonByeongHoRound({
    required this.currentTurnUid,
    required this.order,
    required this.fingers,
    required this.phase,
    this.lastCondition,
    this.loserUid,
  });

  final String currentTurnUid;
  final List<String> order;
  final Map<String, int> fingers;
  final SonByeongHoPhase phase;
  final String? lastCondition;
  final String? loserUid;

  factory SonByeongHoRound.fromMap(Map<String, dynamic> map) {
    final fingersRaw = map['fingers'] as Map<String, dynamic>;
    return SonByeongHoRound(
      currentTurnUid: map['currentTurnUid'] as String,
      order: (map['order'] as List<dynamic>).cast<String>(),
      fingers: fingersRaw.map((key, value) => MapEntry(key, value as int)),
      phase: SonByeongHoPhase.values.byName(map['phase'] as String),
      lastCondition: map['lastCondition'] as String?,
      loserUid: map['loserUid'] as String?,
    );
  }
}
