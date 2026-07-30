import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'mandu_providers.dart';
import 'mandu_round.dart';

class ManduScreen extends ConsumerWidget {
  const ManduScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roundAsync = ref.watch(manduRoundProvider(code));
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
        title: const Text('만두 게임'),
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

          if (round.phase == ManduPhase.finished) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${nicknameOf(round.loserUid ?? '')}님 패배!',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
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

          final isMyTurn = myUid == round.currentTurnUid && round.isActive(myUid);

          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('누적 합', style: Theme.of(context).textTheme.titleMedium),
                Text(
                  '${round.total}',
                  style: Theme.of(context).textTheme.displaySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  '현재 턴: ${nicknameOf(round.currentTurnUid)}',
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
                            uid == myUid ? '${nicknameOf(uid)} (나)' : nicknameOf(uid),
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
                  )
                else
                  const Text(
                    '다른 참가자의 턴입니다.',
                    textAlign: TextAlign.center,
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
