import 'package:flutter/material.dart';

import '../game_play_mode.dart';
import '../game_rules_actions.dart';
import 'game_description_bar.dart';

/// Shared shell for play screens: title, description, manual, host return-to-lobby.
class GamePlayScaffold extends StatelessWidget {
  const GamePlayScaffold({
    required this.gameId,
    required this.title,
    required this.isHost,
    required this.onEndGame,
    required this.body,
    this.showDescription = true,
    super.key,
  });

  final String gameId;
  final String title;
  final bool isHost;
  final VoidCallback onEndGame;
  final Widget body;
  final bool showDescription;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(title),
        actions: [
          ...gameRulesAppBarActions(
            context: context,
            gameId: gameId,
            title: title,
            playMode: GamePlayMode.play,
          ),
          if (isHost)
            TextButton(
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    content: const Text('게임을 중단하고 대기실로 돌아갈까요?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: const Text('취소'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text('확인'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) onEndGame();
              },
              child: const Text('대기실로'),
            ),
        ],
      ),
      body: Column(
        children: [
          if (showDescription) GameDescriptionBar(gameId: gameId),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// Places the turn banner above the game-specific controls.
class GamePlayLayout extends StatelessWidget {
  const GamePlayLayout({
    required this.child,
    this.banner,
    this.padding = const EdgeInsets.all(24),
    super.key,
  });

  final Widget child;
  final Widget? banner;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ?banner,
        Expanded(
          child: Padding(padding: padding, child: child),
        ),
      ],
    );
  }
}
