import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'default_fruit_chain.dart';
import 'fruit_chain_providers.dart';
import 'game_rules_actions.dart';

class FruitChainSettingsScreen extends ConsumerStatefulWidget {
  const FruitChainSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<FruitChainSettingsScreen> createState() => _FruitChainSettingsScreenState();
}

class _FruitChainSettingsScreenState extends ConsumerState<FruitChainSettingsScreen> {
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
      await ref.read(fruitChainRepositoryProvider).startGame(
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
        title: const Text('딸기 당근 수박… 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'fruitChain',
          title: '딸기 당근 수박…',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '과일 이름을 순서대로 이어 붙여 외칩니다.\n'
              '예: 딸기 → 딸기 당근 → 딸기 당근 수박',
            ),
            const SizedBox(height: 16),
            Text(
              '사용 가능한 과일: ${defaultFruitWords.join(', ')}',
              style: Theme.of(context).textTheme.bodyMedium,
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
