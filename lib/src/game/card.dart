class GameCard {
  const GameCard({
    required this.id,
    required this.designId,
    required this.missionText,
    this.pickedByUid,
  });

  final String id;
  final String designId;
  final String missionText;
  final String? pickedByUid;

  factory GameCard.fromMap(String id, Map<String, dynamic> map) {
    return GameCard(
      id: id,
      designId: map['designId'] as String,
      missionText: map['missionText'] as String,
      pickedByUid: map['pickedByUid'] as String?,
    );
  }
}
