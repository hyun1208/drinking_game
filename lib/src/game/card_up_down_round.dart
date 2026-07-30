enum CardUpDownPhase { playing, finished }

class CardUpDownRound {
  const CardUpDownRound({
    required this.phase,
    required this.currentTurnUid,
    required this.order,
    required this.currentRank,
    this.lastGuess,
    this.lastDrawn,
    this.loserUid,
    this.resultCorrect,
  });

  final CardUpDownPhase phase;
  final String currentTurnUid;
  final List<String> order;
  final int currentRank;
  final bool? lastGuess;
  final int? lastDrawn;
  final String? loserUid;
  final bool? resultCorrect;

  factory CardUpDownRound.fromMap(Map<String, dynamic> map) {
    return CardUpDownRound(
      phase: CardUpDownPhase.values.byName(map['phase'] as String),
      currentTurnUid: map['currentTurnUid'] as String,
      order: (map['order'] as List<dynamic>).cast<String>(),
      currentRank: map['currentRank'] as int,
      lastGuess: map['lastGuess'] as bool?,
      lastDrawn: map['lastDrawn'] as int?,
      loserUid: map['loserUid'] as String?,
      resultCorrect: map['resultCorrect'] as bool?,
    );
  }
}
