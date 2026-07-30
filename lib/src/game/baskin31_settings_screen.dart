import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'baskin31_providers.dart';
import 'game_rules_actions.dart';

class Baskin31SettingsScreen extends ConsumerStatefulWidget {
  const Baskin31SettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<Baskin31SettingsScreen> createState() => _Baskin31SettingsScreenState();
}

class _Baskin31SettingsScreenState extends ConsumerState<Baskin31SettingsScreen> {
  int _targetNumber = 31;
  int _maxSay = 3;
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
      await ref.read(baskin31RepositoryProvider).startGame(
            code: widget.code,
            targetNumber: _targetNumber,
            maxSay: _maxSay,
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
        title: const Text('31 게임 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'baskin31',
          title: '31 게임',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Row(
              children: [
                const Text('목표 숫자'),
                const Spacer(),
                DropdownButton<int>(
                  value: _targetNumber,
                  items: const [
                    DropdownMenuItem(value: 21, child: Text('21')),
                    DropdownMenuItem(value: 31, child: Text('31')),
                    DropdownMenuItem(value: 50, child: Text('50')),
                  ],
                  onChanged: (v) => setState(() => _targetNumber = v ?? 31),
                ),
              ],
            ),
            Row(
              children: [
                const Text('한 번에 말할 개수'),
                const Spacer(),
                DropdownButton<int>(
                  value: _maxSay,
                  items: const [
                    DropdownMenuItem(value: 2, child: Text('1~2')),
                    DropdownMenuItem(value: 3, child: Text('1~3')),
                    DropdownMenuItem(value: 4, child: Text('1~4')),
                  ],
                  onChanged: (v) => setState(() => _maxSay = v ?? 3),
                ),
              ],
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
