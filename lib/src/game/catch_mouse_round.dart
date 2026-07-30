enum CatchMousePhase { playing, finished }

class CatchMouseRound {
  const CatchMouseRound({
    required this.targetCount,
    required this.catchCount,
    required this.currentTurnUid,
    required this.order,
    required this.phase,
    this.loserUid,
  });

  final int targetCount;
  final int catchCount;
  final String currentTurnUid;
  final List<String> order;
  final CatchMousePhase phase;
  final String? loserUid;

  factory CatchMouseRound.fromMap(Map<String, dynamic> map) {
    return CatchMouseRound(
      targetCount: map['targetCount'] as int,
      catchCount: map['catchCount'] as int,
      currentTurnUid: map['currentTurnUid'] as String,
      order: (map['order'] as List<dynamic>).cast<String>(),
      phase: CatchMousePhase.values.byName(map['phase'] as String),
      loserUid: map['loserUid'] as String?,
    );
  }
}
