import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'game_of_death_providers.dart';
import 'game_of_death_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

class GameOfDeathScreen extends ConsumerStatefulWidget {
  const GameOfDeathScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<GameOfDeathScreen> createState() => _GameOfDeathScreenState();
}

class _GameOfDeathScreenState extends ConsumerState<GameOfDeathScreen> {
  final _countController = TextEditingController(text: '1');

  @override
  void dispose() {
    _countController.dispose();
    super.dispose();
  }

  Future<void> _resolve(String startUid) async {
    final count = int.tryParse(_countController.text.trim());
    if (count == null || count < 1) return;
    await ref.read(gameOfDeathRepositoryProvider).resolve(
          code: widget.code,
          startUid: startUid,
          count: count,
        );
  }

  void _returnToLobby() {
    ref.read(roomRepositoryProvider).updateStatus(
          code: widget.code,
          status: RoomStatus.waiting,
        );
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(gameOfDeathRoundProvider(widget.code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final participants = ref.watch(roomParticipantsProvider(widget.code)).value ?? [];
    final nicknameOf = NicknameLookup(participants);

    return GamePlayScaffold(
      gameId: 'gameOfDeath',
      title: '더 게임 오브 데스',
      isHost: widget.isHost,
      onEndGame: _returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }

          if (round.phase == GameOfDeathPhase.finished) {
            return GameResultPanel(
              loserName: nicknameOf(round.loserUid ?? ''),
              isHost: widget.isHost,
              onReturnToLobby: _returnToLobby,
            );
          }

          final isPlayer = myUid.isNotEmpty && round.order.contains(myUid);
          final hasPointed = round.points.containsKey(myUid);

          if (round.phase == GameOfDeathPhase.ready) {
            return GamePlayLayout(
              banner: TurnStatusBanner(
                isMyTurn: isPlayer,
                headline: isPlayer ? '당신 차례' : '모두 지목 완료',
                actionHint: isPlayer
                    ? '숫자를 외친 뒤 결과를 확인하세요'
                    : '참가자가 숫자를 외치는 중',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '내 손가락 끝부터 세기 시작합니다.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  for (final uid in round.order)
                    ListTile(
                      leading: Icon(
                        round.points.containsKey(uid) ? Icons.check_circle : Icons.radio_button_unchecked,
                        color: round.points.containsKey(uid) ? Colors.green : null,
                      ),
                      title: Text(nicknameOf.withMe(uid, myUid)),
                      subtitle: round.points.containsKey(uid)
                          ? Text('→ ${nicknameOf(round.points[uid]!)}')
                          : null,
                    ),
                  const Spacer(),
                  TextField(
                    controller: _countController,
                    decoration: const InputDecoration(
                      labelText: '숫자',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: isPlayer ? () => _resolve(myUid) : null,
                    child: const Text('결과 보기'),
                  ),
                ],
              ),
            );
          }

          final myTarget = round.points[myUid];
          return GamePlayLayout(
            banner: TurnStatusBanner(
              isMyTurn: isPlayer && !hasPointed,
              headline: !isPlayer
                  ? '관전 중'
                  : hasPointed
                      ? '지목 완료'
                      : '당신 차례',
              actionHint: !isPlayer
                  ? '참가자들이 지목하는 중'
                  : hasPointed
                      ? '남은 사람들의 지목을 기다리는 중'
                      : '손가락으로 가리킬 사람을 고르세요',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isPlayer) ...[
                  DropdownButtonFormField<String>(
                    value: myTarget != null && round.order.contains(myTarget) ? myTarget : null,
                    decoration: const InputDecoration(
                      labelText: '내가 가리키는 사람',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final uid in round.order)
                        DropdownMenuItem(
                          value: uid,
                          child: Text(nicknameOf.withMe(uid, myUid)),
                        ),
                    ],
                    onChanged: (targetUid) {
                      if (targetUid == null) return;
                      ref.read(gameOfDeathRepositoryProvider).setPoint(
                            code: widget.code,
                            uid: myUid,
                            targetUid: targetUid,
                          );
                    },
                  ),
                  const SizedBox(height: 24),
                ],
                Expanded(
                  child: ListView(
                    children: [
                      for (final uid in round.order)
                        ListTile(
                          leading: Icon(
                            round.points.containsKey(uid)
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            color: round.points.containsKey(uid) ? Colors.green : null,
                          ),
                          title: Text(nicknameOf.withMe(uid, myUid)),
                          subtitle: round.points.containsKey(uid)
                              ? Text('→ ${nicknameOf(round.points[uid]!)}')
                              : const Text('지목 대기'),
                        ),
                    ],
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
