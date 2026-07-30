import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'up_down_providers.dart';
import 'up_down_round.dart';

class UpDownScreen extends ConsumerStatefulWidget {
  const UpDownScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<UpDownScreen> createState() => _UpDownScreenState();
}

class _UpDownScreenState extends ConsumerState<UpDownScreen> {
  final _guessController = TextEditingController();

  @override
  void dispose() {
    _guessController.dispose();
    super.dispose();
  }

  Future<void> _submitGuess(String myUid) async {
    final value = int.tryParse(_guessController.text.trim());
    if (value == null) return;
    await ref.read(upDownRepositoryProvider).guess(
          code: widget.code,
          uid: myUid,
          value: value,
        );
    _guessController.clear();
  }

  String _hintLabel(String? hint) {
    switch (hint) {
      case 'up':
        return 'UP ↑';
      case 'down':
        return 'DOWN ↓';
      case 'correct':
        return '정답!';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(upDownRoundProvider(widget.code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final participants = ref.watch(participantsProvider(widget.code)).value ?? [];

    String nicknameOf(String uid) {
      for (final p in participants) {
        if (p.uid == uid) return p.nickname;
      }
      return uid;
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('업다운 게임'),
        actions: [
          if (widget.isHost)
            TextButton(
              onPressed: () => ref
                  .read(roomRepositoryProvider)
                  .updateStatus(code: widget.code, status: RoomStatus.waiting),
              child: const Text('게임 종료'),
            ),
        ],
      ),
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }
          if (round.phase == UpDownPhase.finished) {
            final drinkers = round.penaltyUids.map(nicknameOf).join(', ');
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '정답: ${round.secretNumber}',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text('$drinkers님 한 잔 마시기'),
                  if (widget.isHost) ...[
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () => ref
                          .read(roomRepositoryProvider)
                          .updateStatus(code: widget.code, status: RoomStatus.waiting),
                      child: const Text('대기실로'),
                    ),
                  ],
                ],
              ),
            );
          }

          final isMyTurn = myUid == round.currentTurnUid;
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text('범위', style: Theme.of(context).textTheme.titleMedium),
                Text(
                  '${round.low} ~ ${round.high}',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 16),
                Text('현재 턴: ${nicknameOf(round.currentTurnUid)}'),
                if (round.lastGuess != null && round.lastHint != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    '마지막: ${round.lastGuess} → ${_hintLabel(round.lastHint)}',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ],
                const Spacer(),
                if (isMyTurn)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _guessController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: InputDecoration(
                            hintText: '${round.low} ~ ${round.high}',
                            border: const OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _submitGuess(myUid),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: () => _submitGuess(myUid),
                        child: const Text('추측'),
                      ),
                    ],
                  )
                else
                  const Text('다른 참가자의 턴입니다.'),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('오류: $e')),
      ),
    );
  }
}
