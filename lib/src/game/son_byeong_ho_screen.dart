import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'son_byeong_ho_providers.dart';
import 'son_byeong_ho_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

class SonByeongHoScreen extends ConsumerStatefulWidget {
  const SonByeongHoScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<SonByeongHoScreen> createState() => _SonByeongHoScreenState();
}

class _SonByeongHoScreenState extends ConsumerState<SonByeongHoScreen> {
  final _conditionController = TextEditingController();

  @override
  void dispose() {
    _conditionController.dispose();
    super.dispose();
  }

  Future<void> _sayCondition(String uid) async {
    final text = _conditionController.text;
    if (text.trim().isEmpty) return;
    await ref.read(sonByeongHoRepositoryProvider).sayCondition(
          code: widget.code,
          uid: uid,
          text: text,
        );
    _conditionController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(sonByeongHoRoundProvider(widget.code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final participants = ref.watch(roomParticipantsProvider(widget.code)).value ?? [];
    final nicknameOf = NicknameLookup(participants);

    void returnToLobby() {
      ref.read(roomRepositoryProvider).updateStatus(
            code: widget.code,
            status: RoomStatus.waiting,
          );
    }

    return GamePlayScaffold(
      gameId: 'sonByeongHo',
      title: '손병호 게임',
      isHost: widget.isHost,
      onEndGame: returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }
          if (round.phase == SonByeongHoPhase.finished) {
            return GameResultPanel(
              loserName: nicknameOf(round.loserUid ?? ''),
              isHost: widget.isHost,
              onReturnToLobby: returnToLobby,
            );
          }

          final isMyTurn = myUid == round.currentTurnUid;

          return GamePlayLayout(
            banner: TurnStatusBanner(
              isMyTurn: isMyTurn,
              headline: isMyTurn ? '당신 차례' : '${nicknameOf(round.currentTurnUid)}님 차례',
              actionHint: isMyTurn ? '조건을 말하거나 해당되면 접으세요' : '대기 중',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (round.lastCondition != null) ...[
                  Text('마지막 조건', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                    round.lastCondition!,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                ],
                Text('손가락', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(
                    children: [
                      for (final uid in round.order)
                        Card(
                          child: ListTile(
                            title: Text(nicknameOf.withMe(uid, myUid)),
                            trailing: Text(
                              '${round.fingers[uid] ?? 0}',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (isMyTurn) ...[
                  TextField(
                    controller: _conditionController,
                    decoration: const InputDecoration(
                      labelText: '조건 말하기',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _sayCondition(myUid),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => _sayCondition(myUid),
                    child: const Text('조건 제출'),
                  ),
                  const SizedBox(height: 12),
                ],
                ElevatedButton(
                  onPressed: (round.fingers[myUid] ?? 0) > 0
                      ? () => ref.read(sonByeongHoRepositoryProvider).foldFinger(
                            code: widget.code,
                            uid: myUid,
                          )
                      : null,
                  child: const Text('해당됨 (접기)'),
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
