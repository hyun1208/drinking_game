enum StrawberryPhase { playing, finished }

class StrawberryRound {
  const StrawberryRound({
    required this.order,
    required this.currentTurnUid,
    required this.requiredCount,
    required this.tapCount,
    required this.phase,
    this.loserUid,
  });

  final List<String> order;
  final String currentTurnUid;
  final int requiredCount;
  final int tapCount;
  final StrawberryPhase phase;
  final String? loserUid;

  factory StrawberryRound.fromMap(Map<String, dynamic> map) {
    return StrawberryRound(
      order: (map['order'] as List<dynamic>).cast<String>(),
      currentTurnUid: map['currentTurnUid'] as String,
      requiredCount: map['requiredCount'] as int,
      tapCount: map['tapCount'] as int? ?? 0,
      phase: StrawberryPhase.values.byName(map['phase'] as String),
      loserUid: map['loserUid'] as String?,
    );
  }
}
