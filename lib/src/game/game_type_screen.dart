import 'package:flutter/material.dart';

import 'apartment_settings_screen.dart';
import 'attendance_settings_screen.dart';
import 'baskin31_settings_screen.dart';
import 'bunny_settings_screen.dart';
import 'card_up_down_settings_screen.dart';
import 'catch_mouse_settings_screen.dart';
import 'choseong_settings_screen.dart';
import 'dj_chain_settings_screen.dart';
import 'fruit_chain_settings_screen.dart';
import 'game_of_death_settings_screen.dart';
import 'game_catalog.dart';
import 'game_play_mode.dart';
import 'game_rules_actions.dart';
import 'game_rules_data.dart';
import 'game_rules_screen.dart';
import 'hongsam_settings_screen.dart';
import 'kings_cup_settings_screen.dart';
import 'mandu_settings_screen.dart';
import 'nunchi_settings_screen.dart';
import 'roulette_settings_screen.dart';
import 'round_settings_screen.dart';
import 'son_byeong_ho_settings_screen.dart';
import 'strawberry_settings_screen.dart';
import 'subway_settings_screen.dart';
import 'up_down_settings_screen.dart';
import 'yi_sun_shin_settings_screen.dart';

class GameTypeScreen extends StatelessWidget {
  const GameTypeScreen({required this.code, required this.category, super.key});

  final String code;
  final GameCategory category;

  Widget _settingsFor(GameTypeInfo gameType) {
    switch (gameType.id) {
      case 'roulette':
        return RouletteSettingsScreen(code: code);
      case 'choseong':
        return ChoseongSettingsScreen(code: code);
      case 'baskin31':
        return Baskin31SettingsScreen(code: code);
      case 'apartment':
        return ApartmentSettingsScreen(code: code);
      case 'nunchi':
        return NunchiSettingsScreen(code: code);
      case 'mandu':
        return ManduSettingsScreen(code: code);
      case 'strawberry':
        return StrawberrySettingsScreen(code: code);
      case 'hongsam':
        return HongsamSettingsScreen(code: code);
      case 'bunny':
        return BunnySettingsScreen(code: code);
      case 'catchMouse':
        return CatchMouseSettingsScreen(code: code);
      case 'attendance':
        return AttendanceSettingsScreen(code: code);
      case 'upDown':
        return UpDownSettingsScreen(code: code);
      case 'subway':
        return SubwaySettingsScreen(code: code);
      case 'sonByeongHo':
        return SonByeongHoSettingsScreen(code: code);
      case 'kingsCup':
        return KingsCupSettingsScreen(code: code);
      case 'djChain':
        return DjChainSettingsScreen(code: code);
      case 'fruitChain':
        return FruitChainSettingsScreen(code: code);
      case 'gameOfDeath':
        return GameOfDeathSettingsScreen(code: code);
      case 'yiSunShin':
        return YiSunShinSettingsScreen(code: code);
      case 'cardUpDown':
        return CardUpDownSettingsScreen(code: code);
      case 'cardDraw':
        return RoundSettingsScreen(code: code);
      default:
        return GameRulesScreen(
          gameId: gameType.id,
          title: gameType.label,
          playMode: gameType.playMode,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(category.label)),
      body: ListView(
        children: [
          for (final gameType in category.gameTypes)
            ListTile(
              title: Text(
                gameType.label,
                style: gameType.available ? null : TextStyle(color: Colors.grey.shade400),
              ),
              subtitle: Text(
                gameType.available
                    ? gameSummaryFor(gameType.id)
                    : '준비 중인 게임입니다.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              isThreeLine: true,
              trailing: gameType.available
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: '설명서',
                          icon: const Icon(Icons.menu_book_outlined),
                          onPressed: () => openGameManual(
                            context,
                            gameId: gameType.id,
                            title: gameType.label,
                            playMode: gameType.playMode,
                          ),
                        ),
                        if (gameType.playMode == GamePlayMode.guide)
                          const Chip(label: Text('가이드')),
                      ],
                    )
                  : const Chip(label: Text('준비중')),
              onTap: gameType.available
                  ? () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) {
                            if (gameType.playMode == GamePlayMode.guide) {
                              return GameRulesScreen(
                                gameId: gameType.id,
                                title: gameType.label,
                                playMode: GamePlayMode.guide,
                              );
                            }
                            return _settingsFor(gameType);
                          },
                        ),
                      );
                    }
                  : null,
            ),
        ],
      ),
    );
  }
}
