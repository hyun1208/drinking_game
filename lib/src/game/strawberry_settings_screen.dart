import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'game_rules_actions.dart';
import 'strawberry_providers.dart';

class StrawberrySettingsScreen extends ConsumerStatefulWidget {
  const StrawberrySettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<StrawberrySettingsScreen> createState() => _StrawberrySettingsScreenState();
}

class _StrawberrySettingsScreenState extends ConsumerState<StrawberrySettingsScreen> {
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
      await ref.read(strawberryRepositoryProvider).startGame(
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
        title: const Text('딸기 게임 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'strawberry',
          title: '딸기 게임',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '자신의 턴에 「딸기」 버튼을 정해진 횟수만큼 누른 뒤 「완료」를 누릅니다. '
              '성공하면 다음 턴으로 넘어가며 필요 횟수가 1씩 늘어납니다(최대 8, 이후 1로 리셋). '
              '횟수를 틀리면 패배합니다.',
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
