enum NunchiPhase { playing, finished }

class NunchiRound {
  const NunchiRound({
    required this.order,
    required this.currentNumber,
    required this.stood,
    required this.claims,
    required this.phase,
    this.loserUid,
  });

  final List<String> order;
  final int currentNumber;
  final Set<String> stood;
  final Map<int, String> claims;
  final NunchiPhase phase;
  final String? loserUid;

  factory NunchiRound.fromMap(Map<String, dynamic> map) {
    final claimsRaw = map['claims'] as Map<String, dynamic>? ?? {};
    return NunchiRound(
      order: (map['order'] as List<dynamic>).cast<String>(),
      currentNumber: map['currentNumber'] as int,
      stood: (map['stood'] as List<dynamic>? ?? []).cast<String>().toSet(),
      claims: claimsRaw.map(
        (key, value) => MapEntry(int.parse(key), value as String),
      ),
      phase: NunchiPhase.values.byName(map['phase'] as String),
      loserUid: map['loserUid'] as String?,
    );
  }
}
