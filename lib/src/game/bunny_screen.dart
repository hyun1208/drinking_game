import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'bunny_providers.dart';
import 'bunny_round.dart';
import 'turn_order.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

class BunnyScreen extends ConsumerWidget {
  const BunnyScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roundAsync = ref.watch(bunnyRoundProvider(code));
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
      gameId: 'bunny',
      title: '바니바니',
      isHost: isHost,
      onEndGame: returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }

          if (round.phase == BunnyPhase.finished) {
            return GameResultPanel(
              loserName: nicknameOf(round.loserUid ?? ''),
              isHost: isHost,
              onReturnToLobby: returnToLobby,
            );
          }

          final isCaller = myUid == round.currentTurnUid;
          final targetUid = round.targetUid;
          final neighbors = targetUid == null
              ? const <String>[]
              : neighborUids(order: round.order, uid: targetUid);
          final isNeighbor = neighbors.contains(myUid);
          final isTarget = targetUid != null && targetUid == myUid;
          final hasAcked = round.acked.contains(myUid);
          final needsCarrot =
              round.phase == BunnyPhase.waitingSides && isNeighbor && !hasAcked;

          return GamePlayLayout(
            banner: _banner(
              round: round,
              nicknameOf: nicknameOf,
              isCaller: isCaller,
              isNeighbor: isNeighbor,
              isTarget: isTarget,
              hasAcked: hasAcked,
              needsCarrot: needsCarrot,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '주최: ${nicknameOf(round.currentTurnUid)}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (round.phase == BunnyPhase.waitingSides) ...[
                  const SizedBox(height: 8),
                  Text(
                    '지목: ${nicknameOf(targetUid ?? '')}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
                const SizedBox(height: 24),
                Expanded(
                  child: ListView(
                    children: [
                      for (final uid in round.order)
                        ListTile(
                          leading: Icon(_leadingIcon(round, uid)),
                          title: Text(nicknameOf.withMe(uid, myUid)),
                          subtitle: Text(_subtitle(round, uid, neighbors) ?? ''),
                          trailing: isCaller &&
                                  round.phase == BunnyPhase.pointing &&
                                  uid != myUid
                              ? IconButton(
                                  icon: const Icon(Icons.touch_app),
                                  tooltip: '지목',
                                  onPressed: () => ref.read(bunnyRepositoryProvider).setTarget(
                                        code: code,
                                        uid: myUid,
                                        targetUid: uid,
                                      ),
                                )
                              : null,
                        ),
                    ],
                  ),
                ),
                if (needsCarrot)
                  ElevatedButton(
                    onPressed: () => ref.read(bunnyRepositoryProvider).acknowledgeCarrot(
                          code: code,
                          uid: myUid,
                        ),
                    child: const Text('당근당근'),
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

  TurnStatusBanner _banner({
    required BunnyRound round,
    required NicknameLookup nicknameOf,
    required bool isCaller,
    required bool isNeighbor,
    required bool isTarget,
    required bool hasAcked,
    required bool needsCarrot,
  }) {
    if (round.phase == BunnyPhase.pointing) {
      if (isCaller) {
        return const TurnStatusBanner(
          isMyTurn: true,
          roleLabel: '주최자',
          headline: '당신 차례',
          actionHint: '바니바니! 지목할 사람을 고르세요',
        );
      }
      return TurnStatusBanner(
        isMyTurn: false,
        headline: '${nicknameOf(round.currentTurnUid)}님 차례',
        actionHint: '지목을 기다리는 중',
      );
    }

    if (needsCarrot) {
      return const TurnStatusBanner(
        isMyTurn: true,
        roleLabel: '양옆',
        headline: '당신 차례',
        actionHint: '당근당근을 외치세요',
      );
    }
    if (isNeighbor && hasAcked) {
      return const TurnStatusBanner(
        isMyTurn: false,
        roleLabel: '양옆',
        headline: '당근당근 완료',
        actionHint: '다음 차례를 기다리는 중',
      );
    }
    if (isTarget) {
      return const TurnStatusBanner(
        isMyTurn: false,
        roleLabel: '지목됨',
        headline: '당신이 지목됐어요',
        actionHint: '양옆의 당근당근을 기다리세요',
      );
    }
    return TurnStatusBanner(
      isMyTurn: false,
      headline: '${nicknameOf(round.targetUid ?? '')}님 지목됨',
      actionHint: '양옆의 당근당근을 기다리는 중',
    );
  }

  IconData _leadingIcon(BunnyRound round, String uid) {
    if (uid == round.currentTurnUid && round.phase == BunnyPhase.pointing) {
      return Icons.record_voice_over;
    }
    if (round.targetUid == uid) {
      return Icons.face;
    }
    if (round.acked.contains(uid)) {
      return Icons.check_circle;
    }
    return Icons.person;
  }

  String? _subtitle(BunnyRound round, String uid, List<String> neighbors) {
    if (round.phase == BunnyPhase.waitingSides && round.targetUid == uid) {
      return '지목됨';
    }
    if (round.phase == BunnyPhase.waitingSides && neighbors.contains(uid)) {
      return round.acked.contains(uid) ? '당근 완료' : '당근 대기';
    }
    return null;
  }
}
