import 'package:flutter/material.dart';

import 'game_play_mode.dart';
import 'game_rules_data.dart';

class GameRulesScreen extends StatelessWidget {
  const GameRulesScreen({
    required this.gameId,
    required this.title,
    this.playMode = GamePlayMode.guide,
    super.key,
  });

  final String gameId;
  final String title;
  final GamePlayMode playMode;

  @override
  Widget build(BuildContext context) {
    final manual = gameManualFor(gameId);
    final theme = Theme.of(context);
    final isGuide = playMode == GamePlayMode.guide;

    return Scaffold(
      appBar: AppBar(title: Text('$title 설명서')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (isGuide) ...[
            Text(
              '오프라인으로 진행하는 게임입니다. 규칙을 확인한 뒤 자리에서 즐겨 주세요.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
          ],
          if (manual == null)
            const Text('설명서 정보가 없습니다.')
          else ...[
            Text(manual.summary, style: theme.textTheme.titleMedium),
            const SizedBox(height: 20),
            _section(theme, '진행 방법', manual.howToPlay),
            if (manual.penalty != null) ...[
              const SizedBox(height: 16),
              _section(theme, '벌칙', manual.penalty!),
            ],
            if (manual.appNotes != null) ...[
              const SizedBox(height: 16),
              _section(theme, '앱에서 하는 방법', manual.appNotes!),
            ],
            if (manual.tips != null) ...[
              const SizedBox(height: 16),
              _section(theme, '팁', manual.tips!),
            ],
          ],
        ],
      ),
    );
  }

  Widget _section(ThemeData theme, String heading, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(heading, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Text(body),
      ],
    );
  }
}
