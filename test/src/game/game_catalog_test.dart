import 'package:drinking_game/src/game/game_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gameCatalog has exactly 4 categories', () {
    expect(gameCatalog.length, 4);
    expect(gameCatalog.map((c) => c.id), [
      'cardGame',
      'talkGuess',
      'reaction',
      'roulette',
    ]);
  });

  test('cardGame, talkGuess, and roulette have available games', () {
    final cardGame = gameCatalog.firstWhere((c) => c.id == 'cardGame');
    expect(cardGame.label, '카드게임');
    expect(cardGame.hasAvailableGame, isTrue);
    expect(cardGame.gameTypes.single.id, 'cardDraw');
    expect(cardGame.gameTypes.single.label, '카드 뽑기');
    expect(cardGame.gameTypes.single.available, isTrue);

    final talkGuess = gameCatalog.firstWhere((c) => c.id == 'talkGuess');
    expect(talkGuess.label, '말하기·맞추기');
    expect(talkGuess.hasAvailableGame, isTrue);
    expect(talkGuess.gameTypes.single.id, 'choseong');
    expect(talkGuess.gameTypes.single.label, '훈민정음');
    expect(talkGuess.gameTypes.single.available, isTrue);

    final roulette = gameCatalog.firstWhere((c) => c.id == 'roulette');
    expect(roulette.label, '회전·룰렛배정');
    expect(roulette.hasAvailableGame, isTrue);
    expect(roulette.gameTypes.single.id, 'roulette');
    expect(roulette.gameTypes.single.label, '룰렛');
    expect(roulette.gameTypes.single.available, isTrue);

    for (final category in gameCatalog.where(
      (c) => c.id != 'cardGame' && c.id != 'talkGuess' && c.id != 'roulette',
    )) {
      expect(
        category.hasAvailableGame,
        isFalse,
        reason: '${category.id} should have no available games',
      );
    }
  });
}
