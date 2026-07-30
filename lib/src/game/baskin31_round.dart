enum Baskin31Phase { playing, finished }

class Baskin31Round {
  const Baskin31Round({
    required this.targetNumber,
    required this.maxSay,
    required this.currentNumber,
    required this.currentTurnUid,
    required this.order,
    required this.phase,
    this.loserUid,
  });

  final int targetNumber;
  final int maxSay;
  final int currentNumber;
  final String currentTurnUid;
  final List<String> order;
  final Baskin31Phase phase;
  final String? loserUid;

  factory Baskin31Round.fromMap(Map<String, dynamic> map) {
    return Baskin31Round(
      targetNumber: map['targetNumber'] as int,
      maxSay: map['maxSay'] as int,
      currentNumber: map['currentNumber'] as int,
      currentTurnUid: map['currentTurnUid'] as String,
      order: (map['order'] as List<dynamic>).cast<String>(),
      phase: Baskin31Phase.values.byName(map['phase'] as String),
      loserUid: map['loserUid'] as String?,
    );
  }
}
