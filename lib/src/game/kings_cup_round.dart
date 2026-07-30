enum KingsCupPhase { playing, finished }

class KingsCupRound {
  const KingsCupRound({
    required this.phase,
    required this.currentTurnUid,
    required this.order,
    required this.deck,
    required this.kingCount,
    this.lastCard,
    this.lastRule,
    this.loserUid,
  });

  final KingsCupPhase phase;
  final String currentTurnUid;
  final List<String> order;
  final List<String> deck;
  final int kingCount;
  final String? lastCard;
  final String? lastRule;
  final String? loserUid;

  factory KingsCupRound.fromMap(Map<String, dynamic> map) {
    return KingsCupRound(
      phase: KingsCupPhase.values.byName(map['phase'] as String),
      currentTurnUid: map['currentTurnUid'] as String,
      order: (map['order'] as List<dynamic>).cast<String>(),
      deck: (map['deck'] as List<dynamic>).cast<String>(),
      kingCount: map['kingCount'] as int,
      lastCard: map['lastCard'] as String?,
      lastRule: map['lastRule'] as String?,
      loserUid: map['loserUid'] as String?,
    );
  }
}
