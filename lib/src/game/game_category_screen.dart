import 'package:flutter/material.dart';

import '../widgets/app_page.dart';
import 'game_catalog.dart';
import 'game_type_screen.dart';

class GameCategoryScreen extends StatelessWidget {
  const GameCategoryScreen({required this.code, super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('게임 분류 선택')),
      body: AppPage(
        child: ListView(
          children: [
            const SectionLabel('CHOOSE A SUIT'),
            const SizedBox(height: 12),
            for (final category in gameCatalog) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  category.label,
                  style: category.hasAvailableGame
                      ? null
                      : TextStyle(color: Colors.grey.shade400),
                ),
                trailing: category.hasAvailableGame
                    ? const Icon(Icons.chevron_right)
                    : const Chip(label: Text('준비중')),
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
              const Divider(height: 1),
            ],
          ],
        ),
      ),
    );
  }
}
