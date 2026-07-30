import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'game_rules_actions.dart';
import 'nunchi_providers.dart';

class NunchiSettingsScreen extends ConsumerStatefulWidget {
  const NunchiSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<NunchiSettingsScreen> createState() => _NunchiSettingsScreenState();
}

class _NunchiSettingsScreenState extends ConsumerState<NunchiSettingsScreen> {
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
      await ref.read(nunchiRepositoryProvider).startGame(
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
        title: const Text('눈치게임 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'nunchi',
          title: '눈치게임',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '눈치를 보며 1부터 순서대로 숫자를 외치며 일어납니다. '
              '「외치기」를 누르면 다음 숫자를 차지합니다. '
              '이미 일어난 사람은 다시 외칠 수 없습니다.',
            ),
            const SizedBox(height: 12),
            const Text(
              '마지막까지 남은 한 사람이 패배합니다.',
              style: TextStyle(fontWeight: FontWeight.w600),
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
