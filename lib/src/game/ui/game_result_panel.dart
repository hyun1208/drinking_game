import 'package:flutter/material.dart';

/// Shared end-of-game view: who lost, the penalty, and the next step.
class GameResultPanel extends StatelessWidget {
  const GameResultPanel({
    required this.loserName,
    required this.isHost,
    required this.onReturnToLobby,
    this.penaltyText = '한 잔 마시기',
    this.detail,
    super.key,
  });

  final String loserName;
  final bool isHost;
  final VoidCallback onReturnToLobby;
  final String penaltyText;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$loserName님 패배!',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              penaltyText,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (detail != null) ...[
              const SizedBox(height: 12),
              Text(
                detail!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
            const SizedBox(height: 28),
            if (isHost)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: onReturnToLobby,
                  child: const Text('대기실로'),
                ),
              )
            else
              Text(
                '방장이 대기실로 옮길 때까지 기다려 주세요.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
