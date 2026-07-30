import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'baskin31_providers.dart';
import 'baskin31_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

class Baskin31Screen extends ConsumerWidget {
  const Baskin31Screen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roundAsync = ref.watch(baskin31RoundProvider(code));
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
      gameId: 'baskin31',
      title: '31 게임',
      isHost: isHost,
      onEndGame: returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }
          if (round.phase == Baskin31Phase.finished) {
            return GameResultPanel(
              loserName: nicknameOf(round.loserUid ?? ''),
              isHost: isHost,
              onReturnToLobby: returnToLobby,
            );
          }

          final isMyTurn = myUid == round.currentTurnUid;

          return GamePlayLayout(
            banner: TurnStatusBanner(
              isMyTurn: isMyTurn,
              headline: isMyTurn ? '당신 차례' : '${nicknameOf(round.currentTurnUid)}님 차례',
              actionHint: isMyTurn ? '1~${round.maxSay}까지 숫자를 외치세요' : '대기 중',
            ),
            child: Column(
              children: [
                Text('현재 숫자', style: Theme.of(context).textTheme.titleMedium),
                Text(
                  '${round.currentNumber} / ${round.targetNumber}',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const Spacer(),
                if (isMyTurn)
                  Wrap(
                    spacing: 12,
                    children: [
                      for (var i = 1; i <= round.maxSay; i++)
                        ElevatedButton(
                          onPressed: () => ref.read(baskin31RepositoryProvider).sayNumbers(
                                code: code,
                                uid: myUid,
                                count: i,
                              ),
                          child: Text('$i'),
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
