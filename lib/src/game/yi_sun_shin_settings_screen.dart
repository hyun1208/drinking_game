import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'game_rules_actions.dart';
import 'yi_sun_shin_providers.dart';

class YiSunShinSettingsScreen extends ConsumerStatefulWidget {
  const YiSunShinSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<YiSunShinSettingsScreen> createState() => _YiSunShinSettingsScreenState();
}

class _YiSunShinSettingsScreenState extends ConsumerState<YiSunShinSettingsScreen> {
  int _maxFills = 5;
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
      await ref.read(yiSunShinRepositoryProvider).startGame(
            code: widget.code,
            maxFills: _maxFills,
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
        title: const Text('이순신 게임 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'yiSunShin',
          title: '이순신 게임',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Row(
              children: [
                const Text('잔 채우기 횟수'),
                const Spacer(),
                DropdownButton<int>(
                  value: _maxFills,
                  items: const [
                    DropdownMenuItem(value: 3, child: Text('3')),
                    DropdownMenuItem(value: 5, child: Text('5')),
                    DropdownMenuItem(value: 7, child: Text('7')),
                  ],
                  onChanged: (v) => setState(() => _maxFills = v ?? 5),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text('동전 앞면이면 잔에 따르고, 뒷면이면 다음 사람에게 넘깁니다.'),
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
