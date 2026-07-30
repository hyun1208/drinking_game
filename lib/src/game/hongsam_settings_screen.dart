import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'game_rules_actions.dart';
import 'hongsam_providers.dart';

class HongsamSettingsScreen extends ConsumerStatefulWidget {
  const HongsamSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<HongsamSettingsScreen> createState() => _HongsamSettingsScreenState();
}

class _HongsamSettingsScreenState extends ConsumerState<HongsamSettingsScreen> {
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
      await ref.read(hongsamRepositoryProvider).startGame(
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
        title: const Text('홍삼 게임 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'hongsam',
          title: '홍삼 게임',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '차례가 온 사람이 두 명을 지목합니다. '
              '지목받은 사람은 순서대로 반응해야 합니다. '
              '잘못 반응하거나 순서를 틀리면 패배합니다.',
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
