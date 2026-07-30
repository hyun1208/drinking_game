enum YiSunShinPhase { playing, finished }

class YiSunShinRound {
  const YiSunShinRound({
    required this.maxFills,
    required this.fillLevel,
    required this.currentTurnUid,
    required this.order,
    required this.phase,
    this.lastFlip,
    this.loserUid,
  });

  final int maxFills;
  final int fillLevel;
  final String currentTurnUid;
  final List<String> order;
  final YiSunShinPhase phase;
  final String? lastFlip;
  final String? loserUid;

  factory YiSunShinRound.fromMap(Map<String, dynamic> map) {
    return YiSunShinRound(
      maxFills: map['maxFills'] as int,
      fillLevel: map['fillLevel'] as int,
      currentTurnUid: map['currentTurnUid'] as String,
      order: (map['order'] as List<dynamic>).cast<String>(),
      phase: YiSunShinPhase.values.byName(map['phase'] as String),
      lastFlip: map['lastFlip'] as String?,
      loserUid: map['loserUid'] as String?,
    );
  }
}
