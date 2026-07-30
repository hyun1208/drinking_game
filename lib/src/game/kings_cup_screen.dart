import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'kings_cup_providers.dart';
import 'kings_cup_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

class KingsCupScreen extends ConsumerWidget {
  const KingsCupScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  String? _lastCardDetail(KingsCupRound round) {
    if (round.lastCard == null) return null;
    final parts = <String>['마지막 카드: ${round.lastCard}'];
    if (round.lastRule != null) parts.add(round.lastRule!);
    return parts.join('\n');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roundAsync = ref.watch(kingsCupRoundProvider(code));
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
      gameId: 'kingsCup',
      title: '킹스컵',
      isHost: isHost,
      onEndGame: returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }
          if (round.phase == KingsCupPhase.finished) {
            return GameResultPanel(
              loserName: nicknameOf(round.loserUid ?? ''),
              isHost: isHost,
              onReturnToLobby: returnToLobby,
              penaltyText: '킹스컵을 마시세요',
              detail: _lastCardDetail(round),
            );
          }

          final isMyTurn = myUid == round.currentTurnUid;

          return GamePlayLayout(
            banner: TurnStatusBanner(
              isMyTurn: isMyTurn,
              headline: isMyTurn ? '당신 차례' : '${nicknameOf(round.currentTurnUid)}님 차례',
              actionHint: isMyTurn ? '카드를 뽑으세요' : '대기 중',
            ),
            child: Column(
              children: [
                Text('킹 ${round.kingCount} / 4', style: Theme.of(context).textTheme.titleLarge),
                if (round.lastCard != null) ...[
                  const SizedBox(height: 24),
                  Text('마지막 카드', style: Theme.of(context).textTheme.titleMedium),
                  Text(round.lastCard!, style: Theme.of(context).textTheme.displaySmall),
                  if (round.lastRule != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(round.lastRule!, textAlign: TextAlign.center),
                    ),
                ],
                const Spacer(),
                if (isMyTurn)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => ref.read(kingsCupRepositoryProvider).drawCard(
                            code: code,
                            uid: myUid,
                          ),
                      child: const Text('카드 뽑기'),
                    ),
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
