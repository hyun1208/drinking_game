enum DjChainPhase { playing, finished }

class DjChainRound {
  const DjChainRound({
    required this.phase,
    required this.artistName,
    required this.usedTitles,
    required this.currentTurnUid,
    required this.order,
    this.loserUid,
  });

  final DjChainPhase phase;
  final String artistName;
  final List<String> usedTitles;
  final String currentTurnUid;
  final List<String> order;
  final String? loserUid;

  factory DjChainRound.fromMap(Map<String, dynamic> map) {
    return DjChainRound(
      phase: DjChainPhase.values.byName(map['phase'] as String),
      artistName: map['artistName'] as String,
      usedTitles: (map['usedTitles'] as List<dynamic>).cast<String>(),
      currentTurnUid: map['currentTurnUid'] as String,
      order: (map['order'] as List<dynamic>).cast<String>(),
      loserUid: map['loserUid'] as String?,
    );
  }
}
