enum ManduPhase { playing, finished }

const manduFingerValues = [0, 5, 10, 15];

class ManduRound {
  const ManduRound({
    required this.total,
    required this.currentTurnUid,
    required this.order,
    required this.active,
    required this.phase,
    this.loserUid,
  });

  final int total;
  final String currentTurnUid;
  final List<String> order;
  final Map<String, bool> active;
  final ManduPhase phase;
  final String? loserUid;

  factory ManduRound.fromMap(Map<String, dynamic> map) {
    final activeRaw = map['active'] as Map<String, dynamic>? ?? {};
    return ManduRound(
      total: map['total'] as int? ?? 0,
      currentTurnUid: map['currentTurnUid'] as String,
      order: (map['order'] as List<dynamic>).cast<String>(),
      active: activeRaw.map((key, value) => MapEntry(key, value as bool)),
      phase: ManduPhase.values.byName(map['phase'] as String),
      loserUid: map['loserUid'] as String?,
    );
  }

  bool isActive(String uid) => active[uid] == true;

  int get activeCount => active.values.where((v) => v).length;
}
