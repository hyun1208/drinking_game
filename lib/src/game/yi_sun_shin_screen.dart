import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';
import 'yi_sun_shin_providers.dart';
import 'yi_sun_shin_round.dart';

class YiSunShinScreen extends ConsumerWidget {
  const YiSunShinScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  String _flipLabel(String? flip) {
    return switch (flip) {
      'heads' => '앞면',
      'tails' => '뒷면',
      _ => '-',
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roundAsync = ref.watch(yiSunShinRoundProvider(code));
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
      gameId: 'yiSunShin',
      title: '이순신 게임',
      isHost: isHost,
      onEndGame: returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }
          if (round.phase == YiSunShinPhase.finished) {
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
              actionHint: isMyTurn ? '동전을 던지세요' : '대기 중',
            ),
            child: Column(
              children: [
                Text('잔 채우기', style: Theme.of(context).textTheme.titleMedium),
                Text(
                  '${round.fillLevel} / ${round.maxFills}',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 16),
                Text('마지막 동전', style: Theme.of(context).textTheme.titleSmall),
                Text(
                  _flipLabel(round.lastFlip),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Spacer(),
                if (isMyTurn)
                  ElevatedButton(
                    onPressed: () => ref.read(yiSunShinRepositoryProvider).flipCoin(
                          code: code,
                          uid: myUid,
                        ),
                    child: const Text('동전 던지기'),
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
