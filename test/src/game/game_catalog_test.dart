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

  test('cardGame is the only category with an available game', () {
    final cardGame = gameCatalog.firstWhere((c) => c.id == 'cardGame');
    expect(cardGame.label, '카드게임');
    expect(cardGame.hasAvailableGame, isTrue);
    expect(cardGame.gameTypes.single.id, 'cardDraw');
    expect(cardGame.gameTypes.single.label, '카드 뽑기');
    expect(cardGame.gameTypes.single.available, isTrue);

    for (final category in gameCatalog.where((c) => c.id != 'cardGame')) {
      expect(category.hasAvailableGame, isFalse, reason: '${category.id} should have no available games');
    }
  });
}
