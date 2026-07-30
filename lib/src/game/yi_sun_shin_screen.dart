import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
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

    String nicknameOf(String uid) {
      for (final p in participants) {
        if (p.uid == uid) return p.nickname;
      }
      return uid;
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('이순신 게임'),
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
          if (round.phase == YiSunShinPhase.finished) {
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

          final isMyTurn = myUid == round.currentTurnUid;
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text('잔 채우기', style: Theme.of(context).textTheme.titleMedium),
                Text(
                  '${round.fillLevel} / ${round.maxFills}',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 16),
                Text('현재 턴: ${nicknameOf(round.currentTurnUid)}'),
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
