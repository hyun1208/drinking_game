import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'up_down_providers.dart';
import 'up_down_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

class UpDownScreen extends ConsumerStatefulWidget {
  const UpDownScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<UpDownScreen> createState() => _UpDownScreenState();
}

class _UpDownScreenState extends ConsumerState<UpDownScreen> {
  final _guessController = TextEditingController();

  @override
  void dispose() {
    _guessController.dispose();
    super.dispose();
  }

  Future<void> _submitGuess(String myUid) async {
    final value = int.tryParse(_guessController.text.trim());
    if (value == null) return;
    await ref.read(upDownRepositoryProvider).guess(
          code: widget.code,
          uid: myUid,
          value: value,
        );
    _guessController.clear();
  }

  String _hintLabel(String? hint) {
    switch (hint) {
      case 'up':
        return 'UP ↑';
      case 'down':
        return 'DOWN ↓';
      case 'correct':
        return '정답!';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(upDownRoundProvider(widget.code));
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
      gameId: 'upDown',
      title: '업다운 게임',
      isHost: widget.isHost,
      onEndGame: returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }
          if (round.phase == UpDownPhase.finished) {
            final drinkers = round.penaltyUids.map((uid) => nicknameOf(uid)).join(', ');
            return GameResultPanel(
              loserName: drinkers,
              isHost: widget.isHost,
              onReturnToLobby: returnToLobby,
              detail: '정답: ${round.secretNumber}',
            );
          }

          final isMyTurn = myUid == round.currentTurnUid;

          return GamePlayLayout(
            banner: TurnStatusBanner(
              isMyTurn: isMyTurn,
              headline: isMyTurn ? '당신 차례' : '${nicknameOf(round.currentTurnUid)}님 차례',
              actionHint: isMyTurn ? '${round.low} ~ ${round.high} 사이 숫자를 추측하세요' : '대기 중',
            ),
            child: Column(
              children: [
                Text('범위', style: Theme.of(context).textTheme.titleMedium),
                Text(
                  '${round.low} ~ ${round.high}',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                if (round.lastGuess != null && round.lastHint != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    '마지막: ${round.lastGuess} → ${_hintLabel(round.lastHint)}',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ],
                const Spacer(),
                if (isMyTurn)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _guessController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: InputDecoration(
                            hintText: '${round.low} ~ ${round.high}',
                            border: const OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _submitGuess(myUid),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: () => _submitGuess(myUid),
                        child: const Text('추측'),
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
