enum GameOfDeathPhase { pointing, ready, finished }

class GameOfDeathRound {
  const GameOfDeathRound({
    required this.order,
    required this.points,
    required this.phase,
    this.loserUid,
  });

  final List<String> order;
  final Map<String, String> points;
  final GameOfDeathPhase phase;
  final String? loserUid;

  factory GameOfDeathRound.fromMap(Map<String, dynamic> map) {
    final pointsRaw = map['points'] as Map<String, dynamic>? ?? {};
    return GameOfDeathRound(
      order: (map['order'] as List<dynamic>).cast<String>(),
      points: pointsRaw.map((key, value) => MapEntry(key, value as String)),
      phase: GameOfDeathPhase.values.byName(map['phase'] as String),
      loserUid: map['loserUid'] as String?,
    );
  }
}

/// Walks the pointing chain from [startUid]'s target as step 1.
String? computeGameOfDeathLoser({
  required Map<String, String> points,
  required String startUid,
  required int count,
}) {
  if (count < 1 || !points.containsKey(startUid)) return null;

  var current = points[startUid]!;
  for (var i = 1; i < count; i++) {
    if (!points.containsKey(current)) return null;
    current = points[current]!;
  }
  return current;
}
