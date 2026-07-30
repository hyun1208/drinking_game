import 'package:flutter/material.dart';

import '../game_play_mode.dart';
import '../game_rules_actions.dart';

/// Shared shell for play screens: title, in-play manual, host end-game action.
class GamePlayScaffold extends StatelessWidget {
  const GamePlayScaffold({
    required this.gameId,
    required this.title,
    required this.isHost,
    required this.onEndGame,
    required this.body,
    super.key,
  });

  final String gameId;
  final String title;
  final bool isHost;
  final VoidCallback onEndGame;
  final Widget body;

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
              onPressed: onEndGame,
              child: const Text('게임 종료'),
            ),
        ],
      ),
      body: body,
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
