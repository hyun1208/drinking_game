import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'card_up_down_providers.dart';
import 'card_up_down_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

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
    final nicknameOf = NicknameLookup(participants);

    void returnToLobby() {
      ref.read(roomRepositoryProvider).updateStatus(
            code: code,
            status: RoomStatus.waiting,
          );
    }

    return GamePlayScaffold(
      gameId: 'cardUpDown',
      title: '카드 업·다운',
      isHost: isHost,
      onEndGame: returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }
          if (round.phase == CardUpDownPhase.finished) {
            return GameResultPanel(
              loserName: nicknameOf(round.loserUid ?? ''),
              isHost: isHost,
              onReturnToLobby: returnToLobby,
              detail: round.lastDrawn != null && round.lastGuess != null
                  ? '${_rankLabel(round.currentRank)} → ${_rankLabel(round.lastDrawn!)} '
                      '(${round.lastGuess! ? 'Up' : 'Down'})'
                  : null,
            );
          }

          final isMyTurn = myUid == round.currentTurnUid;

          return GamePlayLayout(
            banner: TurnStatusBanner(
              isMyTurn: isMyTurn,
              headline: isMyTurn ? '당신 차례' : '${nicknameOf(round.currentTurnUid)}님 차례',
              actionHint: isMyTurn ? '다음 카드가 Up인지 Down인지 맞추세요' : '대기 중',
            ),
            child: Column(
              children: [
                Text('현재 카드', style: Theme.of(context).textTheme.titleMedium),
                Text(
                  _rankLabel(round.currentRank),
                  style: Theme.of(context).textTheme.displayLarge,
                ),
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
                  ),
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
