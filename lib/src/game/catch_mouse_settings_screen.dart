import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'catch_mouse_providers.dart';
import 'game_rules_actions.dart';

class CatchMouseSettingsScreen extends ConsumerStatefulWidget {
  const CatchMouseSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<CatchMouseSettingsScreen> createState() => _CatchMouseSettingsScreenState();
}

class _CatchMouseSettingsScreenState extends ConsumerState<CatchMouseSettingsScreen> {
  int _targetCount = 3;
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
      await ref.read(catchMouseRepositoryProvider).startGame(
            code: widget.code,
            targetCount: _targetCount,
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
        title: const Text('쥐를 잡자 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'catchMouse',
          title: '쥐를 잡자',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Row(
              children: [
                const Text('잡은 횟수 목표'),
                const Spacer(),
                DropdownButton<int>(
                  value: _targetCount,
                  items: const [
                    DropdownMenuItem(value: 2, child: Text('2')),
                    DropdownMenuItem(value: 3, child: Text('3')),
                    DropdownMenuItem(value: 4, child: Text('4')),
                    DropdownMenuItem(value: 5, child: Text('5')),
                  ],
                  onChanged: (v) => setState(() => _targetCount = v ?? 3),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              '목표 횟수에 맞춰 「잡았다」를 외친 사람이 패배합니다.',
              style: TextStyle(color: Colors.grey),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isStarting ? null : _start,
                child: Text(_isStarting ? '시작 중…' : '시작'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
