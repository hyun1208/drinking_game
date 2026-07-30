import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'dj_chain_providers.dart';
import 'game_rules_actions.dart';

class DjChainSettingsScreen extends ConsumerStatefulWidget {
  const DjChainSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<DjChainSettingsScreen> createState() => _DjChainSettingsScreenState();
}

class _DjChainSettingsScreenState extends ConsumerState<DjChainSettingsScreen> {
  final _artistController = TextEditingController();
  bool _isStarting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _artistController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final artistName = _artistController.text.trim();
    if (artistName.isEmpty) {
      setState(() => _errorMessage = '가수 이름을 입력해주세요.');
      return;
    }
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
      await ref.read(djChainRepositoryProvider).startGame(
            code: widget.code,
            artistName: artistName,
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
        title: const Text('DJ 체인 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'djChain',
          title: '디제잉 게임',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _artistController,
              decoration: const InputDecoration(
                labelText: '가수 이름',
                hintText: '예: 아이유',
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _start(),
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
