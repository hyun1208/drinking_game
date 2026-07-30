import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'mandu_providers.dart';
import 'mandu_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

class ManduScreen extends ConsumerWidget {
  const ManduScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roundAsync = ref.watch(manduRoundProvider(code));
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
      gameId: 'mandu',
      title: '만두 게임',
      isHost: isHost,
      onEndGame: returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }

          if (round.phase == ManduPhase.finished) {
            return GameResultPanel(
              loserName: nicknameOf(round.loserUid ?? ''),
              isHost: isHost,
              onReturnToLobby: returnToLobby,
            );
          }

          final isMyTurn = myUid == round.currentTurnUid && round.isActive(myUid);

          return GamePlayLayout(
            banner: TurnStatusBanner(
              isMyTurn: isMyTurn,
              headline: isMyTurn ? '당신 차례' : '${nicknameOf(round.currentTurnUid)}님 차례',
              actionHint: isMyTurn ? '손가락 수를 선택하세요' : '대기 중',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('누적 합', style: Theme.of(context).textTheme.titleMedium),
                Text(
                  '${round.total}',
                  style: Theme.of(context).textTheme.displaySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: ListView(
                    children: [
                      for (final uid in round.order)
                        ListTile(
                          leading: Icon(
                            round.isActive(uid) ? Icons.person : Icons.person_off,
                            color: round.isActive(uid) ? null : Colors.grey,
                          ),
                          title: Text(
                            nicknameOf.withMe(uid, myUid),
                            style: TextStyle(
                              decoration: round.isActive(uid) ? null : TextDecoration.lineThrough,
                              color: round.isActive(uid) ? null : Colors.grey,
                            ),
                          ),
                          trailing: uid == round.currentTurnUid && round.isActive(uid)
                              ? const Icon(Icons.play_arrow)
                              : null,
                        ),
                    ],
                  ),
                ),
                if (isMyTurn)
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final value in manduFingerValues)
                        ElevatedButton(
                          onPressed: () => ref.read(manduRepositoryProvider).playFinger(
                                code: code,
                                uid: myUid,
                                value: value,
                              ),
                          child: Text('$value'),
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
