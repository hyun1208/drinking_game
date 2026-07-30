import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'game_of_death_providers.dart';
import 'game_rules_actions.dart';

class GameOfDeathSettingsScreen extends ConsumerStatefulWidget {
  const GameOfDeathSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<GameOfDeathSettingsScreen> createState() => _GameOfDeathSettingsScreenState();
}

class _GameOfDeathSettingsScreenState extends ConsumerState<GameOfDeathSettingsScreen> {
  bool _isStarting = false;
  String? _errorMessage;

  Future<void> _start() async {
    setState(() {
      _isStarting = true;
      _errorMessage = null;
    });
    try {
      final participants = await ref.read(roomParticipantsProvider(widget.code).future);
      if (participants.isEmpty) {
        setState(() => _errorMessage = '참가자가 없습니다.');
        return;
      }
      await ref.read(gameOfDeathRepositoryProvider).startGame(
            code: widget.code,
            participantUids: participants.map((p) => p.uid).toList(),
          );
      if (mounted) {
        Navigator.of(context).popUntil(ModalRoute.withName(roomLobbyRouteName));
      }
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('더 게임 오브 데스 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'gameOfDeath',
          title: '더 게임 오브 데스',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '모두 손가락으로 지목한 뒤, 술래가 숫자를 외치면 '
              '지목을 따라 세어 마지막에 걸린 사람이 마십니다.',
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const Spacer(),
            ElevatedButton(
              onPressed: _isStarting ? null : _start,
              child: Text(_isStarting ? '시작 중…' : '시작'),
            ),
          ],
        ),
      ),
    );
  }
}
