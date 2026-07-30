import 'package:flutter/material.dart';

import 'game_play_mode.dart';
import 'game_rules_screen.dart';

void openGameManual(
  BuildContext context, {
  required String gameId,
  required String title,
  GamePlayMode playMode = GamePlayMode.play,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => GameRulesScreen(
        gameId: gameId,
        title: title,
        playMode: playMode,
      ),
    ),
  );
}

List<Widget> gameRulesAppBarActions({
  required BuildContext context,
  required String gameId,
  required String title,
  GamePlayMode playMode = GamePlayMode.play,
}) {
  return [
    IconButton(
      tooltip: '설명서',
      icon: const Icon(Icons.menu_book_outlined),
      onPressed: () => openGameManual(
        context,
        gameId: gameId,
        title: title,
        playMode: playMode,
      ),
    ),
  ];
}
