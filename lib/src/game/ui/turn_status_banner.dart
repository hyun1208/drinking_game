import 'package:flutter/material.dart';

/// Shows whose turn it is and what the player should do next.
class TurnStatusBanner extends StatelessWidget {
  const TurnStatusBanner({
    required this.isMyTurn,
    required this.headline,
    this.actionHint,
    this.roleLabel,
    super.key,
  });

  final bool isMyTurn;
  final String headline;
  final String? actionHint;
  final String? roleLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background = isMyTurn
        ? scheme.primaryContainer
        : scheme.onSurface.withValues(alpha: 0.06);
    final foreground = isMyTurn ? scheme.onPrimaryContainer : scheme.onSurface;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      color: background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (roleLabel != null) ...[
            Text(
              roleLabel!,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                color: foreground.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            headline,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(color: foreground),
          ),
          if (actionHint != null) ...[
            const SizedBox(height: 6),
            Text(
              actionHint!,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: foreground.withValues(alpha: 0.85),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
