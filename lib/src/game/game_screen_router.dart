import 'package:flutter/material.dart';

import 'apartment_screen.dart';
import 'attendance_screen.dart';
import 'baskin31_screen.dart';
import 'bunny_screen.dart';
import 'card_draw_screen.dart';
import 'card_up_down_screen.dart';
import 'catch_mouse_screen.dart';
import 'choseong_screen.dart';
import 'dj_chain_screen.dart';
import 'fruit_chain_screen.dart';
import 'game_of_death_screen.dart';
import 'hongsam_screen.dart';
import 'kings_cup_screen.dart';
import 'mandu_screen.dart';
import 'nunchi_screen.dart';
import 'roulette_screen.dart';
import 'son_byeong_ho_screen.dart';
import 'strawberry_screen.dart';
import 'subway_screen.dart';
import 'up_down_screen.dart';
import 'yi_sun_shin_screen.dart';

/// Playable gameType ids routed from the lobby while `RoomStatus.playing`.
const playableGameTypeIds = <String>{
  'cardDraw',
  'roulette',
  'choseong',
  'baskin31',
  'upDown',
  'subway',
  'sonByeongHo',
  'kingsCup',
  'djChain',
  'cardUpDown',
  'fruitChain',
  'gameOfDeath',
  'yiSunShin',
  'nunchi',
  'apartment',
  'mandu',
  'strawberry',
  'hongsam',
  'bunny',
  'catchMouse',
  'attendance',
};

Widget buildGameScreen({
  required String gameType,
  required String code,
  required bool isHost,
}) {
  switch (gameType) {
    case 'roulette':
      return RouletteScreen(code: code, isHost: isHost);
    case 'choseong':
      return ChoseongScreen(code: code, isHost: isHost);
    case 'baskin31':
      return Baskin31Screen(code: code, isHost: isHost);
    case 'apartment':
      return ApartmentScreen(code: code, isHost: isHost);
    case 'nunchi':
      return NunchiScreen(code: code, isHost: isHost);
    case 'mandu':
      return ManduScreen(code: code, isHost: isHost);
    case 'strawberry':
      return StrawberryScreen(code: code, isHost: isHost);
    case 'hongsam':
      return HongsamScreen(code: code, isHost: isHost);
    case 'bunny':
      return BunnyScreen(code: code, isHost: isHost);
    case 'catchMouse':
      return CatchMouseScreen(code: code, isHost: isHost);
    case 'attendance':
      return AttendanceScreen(code: code, isHost: isHost);
    case 'upDown':
      return UpDownScreen(code: code, isHost: isHost);
    case 'subway':
      return SubwayScreen(code: code, isHost: isHost);
    case 'sonByeongHo':
      return SonByeongHoScreen(code: code, isHost: isHost);
    case 'kingsCup':
      return KingsCupScreen(code: code, isHost: isHost);
    case 'djChain':
      return DjChainScreen(code: code, isHost: isHost);
    case 'cardUpDown':
      return CardUpDownScreen(code: code, isHost: isHost);
    case 'fruitChain':
      return FruitChainScreen(code: code, isHost: isHost);
    case 'gameOfDeath':
      return GameOfDeathScreen(code: code, isHost: isHost);
    case 'yiSunShin':
      return YiSunShinScreen(code: code, isHost: isHost);
    case 'cardDraw':
      return CardDrawScreen(code: code, isHost: isHost);
    default:
      return Scaffold(
        body: Center(child: Text('지원하지 않는 게임입니다: $gameType')),
      );
  }
}
