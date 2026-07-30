import 'package:drinking_game/src/game/game_catalog.dart';
import 'package:drinking_game/src/game/game_play_mode.dart';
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

  test('all categories have available games', () {
    for (final category in gameCatalog) {
      expect(category.hasAvailableGame, isTrue, reason: category.id);
    }
  });

  test('playable games default to play mode', () {
    final cardDraw = gameCatalog
        .expand((c) => c.gameTypes)
        .firstWhere((t) => t.id == 'cardDraw');
    expect(cardDraw.playMode, GamePlayMode.play);
  });

  test('guide games use guide play mode', () {
    final bottleCap = gameCatalog
        .expand((c) => c.gameTypes)
        .firstWhere((t) => t.id == 'bottleCap');
    expect(bottleCap.playMode, GamePlayMode.guide);
    expect(bottleCap.available, isTrue);
  });

  test('newly converted play games are play mode', () {
    for (final id in [
      'nunchi',
      'apartment',
      'mandu',
      'yiSunShin',
      'fruitChain',
      'strawberry',
      'hongsam',
      'bunny',
      'catchMouse',
      'attendance',
    ]) {
      final game = gameCatalog.expand((c) => c.gameTypes).firstWhere((t) => t.id == id);
      expect(game.playMode, GamePlayMode.play, reason: id);
    }
  });

  test('new playable games are registered', () {
    final ids = gameCatalog.expand((c) => c.gameTypes).map((t) => t.id).toSet();
    expect(
      ids,
      containsAll([
        'baskin31',
        'upDown',
        'subway',
        'sonByeongHo',
        'kingsCup',
        'djChain',
        'cardUpDown',
        'choseong',
        'roulette',
        'cardDraw',
      ]),
    );
  });
}
