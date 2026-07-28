import 'package:flutter/material.dart';

import '../game/round_settings_screen.dart';
import 'choseong_settings_screen.dart';
import 'game_catalog.dart';
import 'roulette_settings_screen.dart';

class GameTypeScreen extends StatelessWidget {
  const GameTypeScreen({required this.code, required this.category, super.key});

  final String code;
  final GameCategory category;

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
              trailing: gameType.available ? null : const Chip(label: Text('준비중')),
              onTap: gameType.available
                  ? () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) {
                            if (gameType.id == 'roulette') {
                              return RouletteSettingsScreen(code: code);
                            }
                            if (gameType.id == 'choseong') {
                              return ChoseongSettingsScreen(code: code);
                            }
                            return RoundSettingsScreen(code: code);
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
