import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'kings_cup_providers.dart';
import 'kings_cup_round.dart';

class KingsCupScreen extends ConsumerWidget {
  const KingsCupScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roundAsync = ref.watch(kingsCupRoundProvider(code));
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
        title: const Text('킹스컵'),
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
          if (round.phase == KingsCupPhase.finished) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${nicknameOf(round.loserUid ?? '')}님, 킹스컵을 마시세요!',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  if (round.lastCard != null) ...[
                    const SizedBox(height: 16),
                    Text('마지막 카드: ${round.lastCard}'),
                    if (round.lastRule != null) Text(round.lastRule!),
                  ],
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
                Text('킹 ${round.kingCount} / 4', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                Text('현재 턴: ${nicknameOf(round.currentTurnUid)}'),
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
