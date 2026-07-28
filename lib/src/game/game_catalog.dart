class GameTypeInfo {
  const GameTypeInfo({required this.id, required this.label, required this.available});

  final String id;
  final String label;
  final bool available;
}

class GameCategory {
  const GameCategory({required this.id, required this.label, required this.gameTypes});

  final String id;
  final String label;
  final List<GameTypeInfo> gameTypes;

  bool get hasAvailableGame => gameTypes.any((type) => type.available);
}

const gameCatalog = <GameCategory>[
  GameCategory(
    id: 'cardGame',
    label: '카드게임',
    gameTypes: [
      GameTypeInfo(id: 'cardDraw', label: '카드 뽑기', available: true),
    ],
  ),
  GameCategory(
    id: 'talkGuess',
    label: '말하기·맞추기',
    gameTypes: [
      GameTypeInfo(id: 'choseong', label: '훈민정음', available: true),
    ],
  ),
  GameCategory(id: 'reaction', label: '반응·순발력', gameTypes: []),
  GameCategory(
    id: 'roulette',
    label: '회전·룰렛배정',
    gameTypes: [
      GameTypeInfo(id: 'roulette', label: '룰렛', available: true),
    ],
  ),
];
