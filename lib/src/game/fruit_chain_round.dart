enum FruitChainPhase { playing, finished }

class FruitChainRound {
  const FruitChainRound({
    required this.phase,
    required this.chain,
    required this.currentTurnUid,
    required this.order,
    this.loserUid,
  });

  final FruitChainPhase phase;
  final List<String> chain;
  final String currentTurnUid;
  final List<String> order;
  final String? loserUid;

  factory FruitChainRound.fromMap(Map<String, dynamic> map) {
    return FruitChainRound(
      phase: FruitChainPhase.values.byName(map['phase'] as String),
      chain: (map['chain'] as List<dynamic>).cast<String>(),
      currentTurnUid: map['currentTurnUid'] as String,
      order: (map['order'] as List<dynamic>).cast<String>(),
      loserUid: map['loserUid'] as String?,
    );
  }
}
