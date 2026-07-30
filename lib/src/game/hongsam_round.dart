enum HongsamPhase { picking, responding, finished }

class HongsamRound {
  const HongsamRound({
    required this.order,
    required this.currentTurnUid,
    required this.phase,
    required this.step,
    this.expectedResponder,
    this.nextExpected,
    this.loserUid,
  });

  final List<String> order;
  final String currentTurnUid;
  final HongsamPhase phase;
  final int step;
  final String? expectedResponder;
  final String? nextExpected;
  final String? loserUid;

  factory HongsamRound.fromMap(Map<String, dynamic> map) {
    return HongsamRound(
      order: (map['order'] as List<dynamic>).cast<String>(),
      currentTurnUid: map['currentTurnUid'] as String,
      phase: HongsamPhase.values.byName(map['phase'] as String),
      step: map['step'] as int? ?? 0,
      expectedResponder: map['expectedResponder'] as String?,
      nextExpected: map['nextExpected'] as String?,
      loserUid: map['loserUid'] as String?,
    );
  }
}
