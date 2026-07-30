enum UpDownPhase { playing, finished }

enum UpDownPenaltyMode { answerer, neighbors }

class UpDownRound {
  const UpDownRound({
    required this.min,
    required this.max,
    required this.secretNumber,
    required this.low,
    required this.high,
    required this.currentTurnUid,
    required this.order,
    required this.phase,
    required this.penaltyMode,
    this.lastGuess,
    this.lastHint,
    required this.penaltyUids,
  });

  final int min;
  final int max;
  final int secretNumber;
  final int low;
  final int high;
  final String currentTurnUid;
  final List<String> order;
  final UpDownPhase phase;
  final UpDownPenaltyMode penaltyMode;
  final int? lastGuess;
  final String? lastHint;
  final List<String> penaltyUids;

  factory UpDownRound.fromMap(Map<String, dynamic> map) {
    return UpDownRound(
      min: map['min'] as int,
      max: map['max'] as int,
      secretNumber: map['secretNumber'] as int,
      low: map['low'] as int,
      high: map['high'] as int,
      currentTurnUid: map['currentTurnUid'] as String,
      order: (map['order'] as List<dynamic>).cast<String>(),
      phase: UpDownPhase.values.byName(map['phase'] as String),
      penaltyMode: UpDownPenaltyMode.values.byName(map['penaltyMode'] as String),
      lastGuess: map['lastGuess'] as int?,
      lastHint: map['lastHint'] as String?,
      penaltyUids: (map['penaltyUids'] as List<dynamic>? ?? const []).cast<String>(),
    );
  }
}
