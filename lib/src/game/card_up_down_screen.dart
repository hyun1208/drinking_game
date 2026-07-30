import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'card_up_down_providers.dart';
import 'card_up_down_round.dart';

class CardUpDownScreen extends ConsumerWidget {
  const CardUpDownScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  static String _rankLabel(int rank) {
    const labels = {
      1: 'A',
      11: 'J',
      12: 'Q',
      13: 'K',
    };
    return labels[rank] ?? '$rank';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roundAsync = ref.watch(cardUpDownRoundProvider(code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final participants = ref.watch(roomParticipantsProvider(code)).value ?? [];

    String nicknameOf(String uid) {
      for (final p in participants) {
        if (p.uid == uid) return p.nickname;
      }
      return uid;
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('카드 업·다운'),
        actions: [
          if (isHost)
            TextButton(
              onPressed: () => ref
                  .read(roomRepositoryProvider)
                  .updateStatus(code: code, status: RoomStatus.waiting),
              child: const Text('게임 종료'),
            ),
        ],
      ),
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }
          if (round.phase == CardUpDownPhase.finished) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${nicknameOf(round.loserUid ?? '')}님 패배!',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (round.lastDrawn != null && round.lastGuess != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      '${_rankLabel(round.currentRank)} → ${_rankLabel(round.lastDrawn!)} '
                      '(${round.lastGuess! ? 'Up' : 'Down'})',
                    ),
                  ],
                  const SizedBox(height: 8),
                  const Text('한 잔 마시기'),
                  if (isHost) ...[
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () => ref
                          .read(roomRepositoryProvider)
                          .updateStatus(code: code, status: RoomStatus.waiting),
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
                Text('현재 카드', style: Theme.of(context).textTheme.titleMedium),
                Text(
                  _rankLabel(round.currentRank),
                  style: Theme.of(context).textTheme.displayLarge,
                ),
                const SizedBox(height: 16),
                Text('현재 턴: ${nicknameOf(round.currentTurnUid)}'),
                if (round.lastDrawn != null && round.lastGuess != null && round.resultCorrect == true) ...[
                  const SizedBox(height: 16),
                  Text(
                    '이전: ${_rankLabel(round.lastDrawn!)} (${round.lastGuess! ? 'Up' : 'Down'} ✓)',
                  ),
                ],
                const Spacer(),
                if (isMyTurn)
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => ref.read(cardUpDownRepositoryProvider).guess(
                                code: code,
                                uid: myUid,
                                isUp: false,
                              ),
                          child: const Text('Down'),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => ref.read(cardUpDownRepositoryProvider).guess(
                                code: code,
                                uid: myUid,
                                isUp: true,
                              ),
                          child: const Text('Up'),
                        ),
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
