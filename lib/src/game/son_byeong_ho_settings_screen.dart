import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'game_rules_actions.dart';
import 'son_byeong_ho_providers.dart';

class SonByeongHoSettingsScreen extends ConsumerStatefulWidget {
  const SonByeongHoSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<SonByeongHoSettingsScreen> createState() => _SonByeongHoSettingsScreenState();
}

class _SonByeongHoSettingsScreenState extends ConsumerState<SonByeongHoSettingsScreen> {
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
      await ref.read(sonByeongHoRepositoryProvider).startGame(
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
        title: const Text('손병호 게임 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'sonByeongHo',
          title: '손병호 게임',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text('손가락 5개로 시작합니다. 조건에 해당되면 접기 버튼을 누르세요.'),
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
