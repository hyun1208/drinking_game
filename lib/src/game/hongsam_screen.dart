import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'hongsam_providers.dart';
import 'hongsam_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

class HongsamScreen extends ConsumerStatefulWidget {
  const HongsamScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<HongsamScreen> createState() => _HongsamScreenState();
}

class _HongsamScreenState extends ConsumerState<HongsamScreen> {
  final Set<String> _selectedTargets = {};

  void _toggleTarget(String uid) {
    setState(() {
      if (_selectedTargets.contains(uid)) {
        _selectedTargets.remove(uid);
      } else if (_selectedTargets.length < 2) {
        _selectedTargets.add(uid);
      }
    });
  }

  Future<void> _confirmTargets(HongsamRound round) async {
    if (_selectedTargets.length != 2) return;
    final targets = _selectedTargets.toList();
    await ref.read(hongsamRepositoryProvider).confirmTargets(
          code: widget.code,
          uid: round.currentTurnUid,
          first: targets[0],
          second: targets[1],
        );
    if (mounted) setState(() => _selectedTargets.clear());
  }

  void _returnToLobby() {
    ref.read(roomRepositoryProvider).updateStatus(
          code: widget.code,
          status: RoomStatus.waiting,
        );
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(hongsamRoundProvider(widget.code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final participants = ref.watch(roomParticipantsProvider(widget.code)).value ?? [];
    final nicknameOf = NicknameLookup(participants);

    return GamePlayScaffold(
      gameId: 'hongsam',
      title: '홍삼 게임',
      isHost: widget.isHost,
      onEndGame: _returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }

          if (round.phase == HongsamPhase.finished) {
            return GameResultPanel(
              loserName: nicknameOf(round.loserUid ?? ''),
              isHost: widget.isHost,
              onReturnToLobby: _returnToLobby,
            );
          }

          if (round.phase == HongsamPhase.responding) {
            final expected = round.expectedResponder;
            final isMyTurn = myUid.isNotEmpty && myUid == expected;

            return GamePlayLayout(
              banner: TurnStatusBanner(
                isMyTurn: isMyTurn,
                roleLabel: '반응',
                headline: isMyTurn ? '당신 차례' : '${nicknameOf(expected ?? '')}님 차례',
                actionHint: isMyTurn ? '반응하기를 누르세요' : '지목된 사람의 반응을 기다리는 중',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    expected != null ? nicknameOf(expected) : '',
                    style: Theme.of(context).textTheme.displaySmall,
                    textAlign: TextAlign.center,
                  ),
                  if (round.nextExpected != null && round.step == 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      '다음: ${nicknameOf(round.nextExpected!)}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                  const Spacer(),
                  if (isMyTurn)
                    ElevatedButton(
                      onPressed: () => ref.read(hongsamRepositoryProvider).respond(
                            code: widget.code,
                            uid: myUid,
                          ),
                      child: const Text('반응하기'),
                    ),
                ],
              ),
            );
          }

          final isPicker = myUid.isNotEmpty && myUid == round.currentTurnUid;

          return GamePlayLayout(
            banner: TurnStatusBanner(
              isMyTurn: isPicker,
              roleLabel: '지목',
              headline: isPicker ? '당신 차례' : '${nicknameOf(round.currentTurnUid)}님 차례',
              actionHint: isPicker
                  ? '두 명을 선택하세요 (${_selectedTargets.length}/2)'
                  : '지목하는 사람을 기다리는 중',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    children: [
                      for (final uid in round.order)
                        CheckboxListTile(
                          value: _selectedTargets.contains(uid),
                          onChanged: isPicker ? (_) => _toggleTarget(uid) : null,
                          title: Text(nicknameOf.withMe(uid, myUid)),
                          controlAffinity: ListTileControlAffinity.leading,
                        ),
                    ],
                  ),
                ),
                if (isPicker)
                  ElevatedButton(
                    onPressed: _selectedTargets.length == 2 ? () => _confirmTargets(round) : null,
                    child: const Text('지목 확정'),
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
