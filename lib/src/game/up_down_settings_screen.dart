import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import 'game_rules_actions.dart';
import 'up_down_providers.dart';
import 'up_down_round.dart';

class UpDownSettingsScreen extends ConsumerStatefulWidget {
  const UpDownSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<UpDownSettingsScreen> createState() => _UpDownSettingsScreenState();
}

class _UpDownSettingsScreenState extends ConsumerState<UpDownSettingsScreen> {
  int _max = 100;
  UpDownPenaltyMode _penaltyMode = UpDownPenaltyMode.answerer;
  bool _isStarting = false;
  String? _errorMessage;

  Future<void> _start() async {
    setState(() {
      _isStarting = true;
      _errorMessage = null;
    });
    try {
      final participants = await ref.read(participantsProvider(widget.code).future);
      if (participants.isEmpty) {
        setState(() => _errorMessage = '참가자가 없습니다.');
        return;
      }
      await ref.read(upDownRepositoryProvider).startGame(
            code: widget.code,
            min: 1,
            max: _max,
            participantUids: participants.map((p) => p.uid).toList(),
            penaltyMode: _penaltyMode,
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
        title: const Text('업다운 게임 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'upDown',
          title: '업앤다운',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Row(
              children: [
                const Text('숫자 범위'),
                const Spacer(),
                DropdownButton<int>(
                  value: _max,
                  items: const [
                    DropdownMenuItem(value: 50, child: Text('1 ~ 50')),
                    DropdownMenuItem(value: 100, child: Text('1 ~ 100')),
                  ],
                  onChanged: (v) => setState(() => _max = v ?? 100),
                ),
              ],
            ),
            Row(
              children: [
                const Text('벌칙 대상'),
                const Spacer(),
                DropdownButton<UpDownPenaltyMode>(
                  value: _penaltyMode,
                  items: const [
                    DropdownMenuItem(
                      value: UpDownPenaltyMode.answerer,
                      child: Text('맞힌 사람'),
                    ),
                    DropdownMenuItem(
                      value: UpDownPenaltyMode.neighbors,
                      child: Text('양옆 사람'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _penaltyMode = v ?? UpDownPenaltyMode.answerer),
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
