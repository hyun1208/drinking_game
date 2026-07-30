import 'game_play_mode.dart';

class GameTypeInfo {
  const GameTypeInfo({
    required this.id,
    required this.label,
    required this.available,
    this.playMode = GamePlayMode.play,
  });

  final String id;
  final String label;
  final bool available;
  final GamePlayMode playMode;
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
      GameTypeInfo(id: 'kingsCup', label: '킹스 컵', available: true),
      GameTypeInfo(id: 'cardUpDown', label: '업앤다운 (카드)', available: true),
      GameTypeInfo(
        id: 'bottleCap',
        label: '병뚜껑 꼬리치기',
        available: true,
        playMode: GamePlayMode.guide,
      ),
    ],
  ),
  GameCategory(
    id: 'talkGuess',
    label: '말하기·맞추기',
    gameTypes: [
      GameTypeInfo(id: 'choseong', label: '훈민정음', available: true),
      GameTypeInfo(id: 'subway', label: '지하철 게임', available: true),
      GameTypeInfo(id: 'sonByeongHo', label: '손병호 게임', available: true),
      GameTypeInfo(id: 'djChain', label: '디제잉 게임', available: true),
      GameTypeInfo(id: 'fruitChain', label: '딸기 당근 수박…', available: true),
      GameTypeInfo(id: 'attendance', label: '출석부 게임', available: true),
    ],
  ),
  GameCategory(
    id: 'reaction',
    label: '반응·순발력',
    gameTypes: [
      GameTypeInfo(id: 'baskin31', label: '31 게임', available: true),
      GameTypeInfo(id: 'upDown', label: '업앤다운', available: true),
      GameTypeInfo(id: 'gameOfDeath', label: '더 게임 오브 데스', available: true),
      GameTypeInfo(id: 'nunchi', label: '눈치게임', available: true),
      GameTypeInfo(id: 'apartment', label: '아파트 게임', available: true),
      GameTypeInfo(id: 'mandu', label: '만두 게임', available: true),
      GameTypeInfo(id: 'strawberry', label: '딸기 게임', available: true),
      GameTypeInfo(id: 'hongsam', label: '홍삼 게임', available: true),
      GameTypeInfo(id: 'bunny', label: '바니바니', available: true),
      GameTypeInfo(id: 'catchMouse', label: '쥐를 잡자', available: true),
      GameTypeInfo(
        id: 'cleopatra',
        label: '클레오파트라',
        available: true,
        playMode: GamePlayMode.guide,
      ),
    ],
  ),
  GameCategory(
    id: 'roulette',
    label: '회전·룰렛배정',
    gameTypes: [
      GameTypeInfo(id: 'roulette', label: '룰렛', available: true),
      GameTypeInfo(id: 'yiSunShin', label: '이순신 게임', available: true),
    ],
  ),
];
