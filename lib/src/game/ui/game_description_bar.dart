import 'package:flutter/material.dart';

import '../game_rules_data.dart';

/// Always-visible short rules summary during play.
class GameDescriptionBar extends StatelessWidget {
  const GameDescriptionBar({required this.gameId, super.key});

  final String gameId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final manual = gameManualFor(gameId);
    final summary = manual?.summary ?? '규칙 설명이 준비되어 있습니다.';
    final penalty = manual?.penalty;

    return Material(
      color: theme.colorScheme.secondary.withValues(alpha: 0.12),
      child: InkWell(
        onTap: null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '게임 설명',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.secondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(summary, style: theme.textTheme.bodyMedium),
              if (penalty != null && penalty.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '벌칙: $penalty',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
