import 'package:flutter/material.dart';

import 'game_catalog.dart';
import 'game_type_screen.dart';

class GameCategoryScreen extends StatelessWidget {
  const GameCategoryScreen({required this.code, super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('게임 분류 선택')),
      body: ListView(
        children: [
          for (final category in gameCatalog)
            ListTile(
              title: Text(
                category.label,
                style: category.hasAvailableGame ? null : TextStyle(color: Colors.grey.shade400),
              ),
              trailing: category.hasAvailableGame ? null : const Chip(label: Text('준비중')),
              onTap: category.hasAvailableGame
                  ? () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => GameTypeScreen(code: code, category: category),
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
