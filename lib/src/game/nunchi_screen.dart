import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'nunchi_providers.dart';
import 'nunchi_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

class NunchiScreen extends ConsumerWidget {
  const NunchiScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roundAsync = ref.watch(nunchiRoundProvider(code));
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
      gameId: 'nunchi',
      title: '눈치게임',
      isHost: isHost,
      onEndGame: returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }

          if (round.phase == NunchiPhase.finished) {
            return GameResultPanel(
              loserName: nicknameOf(round.loserUid ?? ''),
              isHost: isHost,
              onReturnToLobby: returnToLobby,
            );
          }

          final nextNumber = round.currentNumber + 1;
          final hasStood = round.stood.contains(myUid);
          final canClaim = myUid.isNotEmpty && round.order.contains(myUid) && !hasStood;

          return GamePlayLayout(
            banner: TurnStatusBanner(
              isMyTurn: canClaim,
              headline: canClaim
                  ? '지금 외칠 수 있어요'
                  : hasStood
                      ? '이미 일어났습니다'
                      : '관전 중',
              actionHint: canClaim
                  ? '$nextNumber을 외치려면 아래 버튼을 누르세요'
                  : hasStood
                      ? '남은 사람들을 기다려 주세요'
                      : '참가자만 외칠 수 있습니다',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '다음 숫자',
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                Text(
                  '$nextNumber',
                  style: Theme.of(context).textTheme.displayLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  '현재 ${round.currentNumber}까지 외침',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: ListView(
                    children: [
                      for (final uid in round.order)
                        ListTile(
                          leading: Icon(
                            round.stood.contains(uid) ? Icons.check_circle : Icons.radio_button_unchecked,
                            color: round.stood.contains(uid) ? Colors.green : null,
                          ),
                          title: Text(nicknameOf.withMe(uid, myUid)),
                          subtitle: Text(_claimLabel(round, uid) ?? ''),
                        ),
                    ],
                  ),
                ),
                if (canClaim)
                  ElevatedButton(
                    onPressed: () => ref.read(nunchiRepositoryProvider).claimNext(
                          code: code,
                          uid: myUid,
                        ),
                    child: Text('외치기 ($nextNumber)'),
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

  String? _claimLabel(NunchiRound round, String uid) {
    for (final entry in round.claims.entries) {
      if (entry.value == uid) {
        return '${entry.key}번 외침';
      }
    }
    if (!round.stood.contains(uid)) {
      return '대기 중';
    }
    return null;
  }
}
