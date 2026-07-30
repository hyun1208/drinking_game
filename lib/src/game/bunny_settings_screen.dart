import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'bunny_providers.dart';
import 'game_rules_actions.dart';

class BunnySettingsScreen extends ConsumerStatefulWidget {
  const BunnySettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<BunnySettingsScreen> createState() => _BunnySettingsScreenState();
}

class _BunnySettingsScreenState extends ConsumerState<BunnySettingsScreen> {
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
      await ref.read(bunnyRepositoryProvider).startGame(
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
        title: const Text('바니바니 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'bunny',
          title: '바니바니',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '주최자가 「바니바니」로 다른 사람을 지목합니다. '
              '지목된 사람 양옆은 「당근당근」으로 응답해야 합니다. '
              '잘못된 사람이 당근을 누르거나 자기 자신을 지목하면 패배합니다.',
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
