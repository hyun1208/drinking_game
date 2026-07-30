enum BunnyPhase { pointing, waitingSides, finished }

class BunnyRound {
  const BunnyRound({
    required this.order,
    required this.currentTurnUid,
    required this.phase,
    required this.acked,
    this.targetUid,
    this.loserUid,
  });

  final List<String> order;
  final String currentTurnUid;
  final BunnyPhase phase;
  final Set<String> acked;
  final String? targetUid;
  final String? loserUid;

  factory BunnyRound.fromMap(Map<String, dynamic> map) {
    return BunnyRound(
      order: (map['order'] as List<dynamic>).cast<String>(),
      currentTurnUid: map['currentTurnUid'] as String,
      phase: BunnyPhase.values.byName(map['phase'] as String),
      acked: (map['acked'] as List<dynamic>? ?? []).cast<String>().toSet(),
      targetUid: map['targetUid'] as String?,
      loserUid: map['loserUid'] as String?,
    );
  }
}
