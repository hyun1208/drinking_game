enum AttendancePhase { playing, finished }

class AttendanceRound {
  const AttendanceRound({
    required this.order,
    required this.currentTurnUid,
    required this.phase,
    this.lastPointAtUid,
    this.lastSayNameUid,
    this.pendingResponseUid,
    this.loserUid,
  });

  final List<String> order;
  final String currentTurnUid;
  final AttendancePhase phase;
  final String? lastPointAtUid;
  final String? lastSayNameUid;
  final String? pendingResponseUid;
  final String? loserUid;

  factory AttendanceRound.fromMap(Map<String, dynamic> map) {
    return AttendanceRound(
      order: (map['order'] as List<dynamic>).cast<String>(),
      currentTurnUid: map['currentTurnUid'] as String,
      phase: AttendancePhase.values.byName(map['phase'] as String),
      lastPointAtUid: map['lastPointAtUid'] as String?,
      lastSayNameUid: map['lastSayNameUid'] as String?,
      pendingResponseUid: map['pendingResponseUid'] as String?,
      loserUid: map['loserUid'] as String?,
    );
  }
}
