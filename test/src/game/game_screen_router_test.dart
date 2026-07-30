import 'package:drinking_game/src/game/apartment_screen.dart';
import 'package:drinking_game/src/game/attendance_screen.dart';
import 'package:drinking_game/src/game/baskin31_screen.dart';
import 'package:drinking_game/src/game/bunny_screen.dart';
import 'package:drinking_game/src/game/card_draw_screen.dart';
import 'package:drinking_game/src/game/card_up_down_screen.dart';
import 'package:drinking_game/src/game/catch_mouse_screen.dart';
import 'package:drinking_game/src/game/choseong_screen.dart';
import 'package:drinking_game/src/game/dj_chain_screen.dart';
import 'package:drinking_game/src/game/fruit_chain_screen.dart';
import 'package:drinking_game/src/game/game_catalog.dart';
import 'package:drinking_game/src/game/game_play_mode.dart';
import 'package:drinking_game/src/game/game_of_death_screen.dart';
import 'package:drinking_game/src/game/game_screen_router.dart';
import 'package:drinking_game/src/game/hongsam_screen.dart';
import 'package:drinking_game/src/game/kings_cup_screen.dart';
import 'package:drinking_game/src/game/mandu_screen.dart';
import 'package:drinking_game/src/game/nunchi_screen.dart';
import 'package:drinking_game/src/game/roulette_screen.dart';
import 'package:drinking_game/src/game/son_byeong_ho_screen.dart';
import 'package:drinking_game/src/game/strawberry_screen.dart';
import 'package:drinking_game/src/game/subway_screen.dart';
import 'package:drinking_game/src/game/up_down_screen.dart';
import 'package:drinking_game/src/game/yi_sun_shin_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('playableGameTypeIds covers every catalog play entry', () {
    final catalogPlayIds = gameCatalog
        .expand((c) => c.gameTypes)
        .where((t) => t.available && t.playMode == GamePlayMode.play)
        .map((t) => t.id)
        .toSet();
    expect(catalogPlayIds, playableGameTypeIds);
  });

  test('only bottleCap and cleopatra remain guide', () {
    final guides = gameCatalog
        .expand((c) => c.gameTypes)
        .where((t) => t.playMode == GamePlayMode.guide)
        .map((t) => t.id)
        .toSet();
    expect(guides, {'bottleCap', 'cleopatra'});
  });

  test('buildGameScreen maps each playable id', () {
    final cases = <String, Type>{
      'cardDraw': CardDrawScreen,
      'roulette': RouletteScreen,
      'choseong': ChoseongScreen,
      'baskin31': Baskin31Screen,
      'upDown': UpDownScreen,
      'subway': SubwayScreen,
      'sonByeongHo': SonByeongHoScreen,
      'kingsCup': KingsCupScreen,
      'djChain': DjChainScreen,
      'cardUpDown': CardUpDownScreen,
      'fruitChain': FruitChainScreen,
      'gameOfDeath': GameOfDeathScreen,
      'yiSunShin': YiSunShinScreen,
      'nunchi': NunchiScreen,
      'apartment': ApartmentScreen,
      'mandu': ManduScreen,
      'strawberry': StrawberryScreen,
      'hongsam': HongsamScreen,
      'bunny': BunnyScreen,
      'catchMouse': CatchMouseScreen,
      'attendance': AttendanceScreen,
    };
    expect(cases.keys.toSet(), playableGameTypeIds);
    for (final entry in cases.entries) {
      expect(
        buildGameScreen(gameType: entry.key, code: '1', isHost: true).runtimeType,
        entry.value,
        reason: entry.key,
      );
    }
  });
}
