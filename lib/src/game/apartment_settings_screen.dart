import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'apartment_providers.dart';
import 'game_rules_actions.dart';

class ApartmentSettingsScreen extends ConsumerStatefulWidget {
  const ApartmentSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<ApartmentSettingsScreen> createState() => _ApartmentSettingsScreenState();
}

class _ApartmentSettingsScreenState extends ConsumerState<ApartmentSettingsScreen> {
  int _targetFloor = 7;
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
      await ref.read(apartmentRepositoryProvider).startGame(
            code: widget.code,
            targetFloor: _targetFloor,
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
        title: const Text('아파트 게임 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'apartment',
          title: '아파트 게임',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Row(
              children: [
                const Text('목표 층수'),
                const Spacer(),
                DropdownButton<int>(
                  value: _targetFloor,
                  items: const [
                    DropdownMenuItem(value: 5, child: Text('5층')),
                    DropdownMenuItem(value: 7, child: Text('7층')),
                    DropdownMenuItem(value: 10, child: Text('10층')),
                    DropdownMenuItem(value: 15, child: Text('15층')),
                  ],
                  onChanged: (v) => setState(() => _targetFloor = v ?? 7),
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
