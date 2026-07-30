import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'default_fruit_chain.dart';
import 'fruit_chain_providers.dart';
import 'fruit_chain_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

class FruitChainScreen extends ConsumerStatefulWidget {
  const FruitChainScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<FruitChainScreen> createState() => _FruitChainScreenState();
}

class _FruitChainScreenState extends ConsumerState<FruitChainScreen> {
  final _wordController = TextEditingController();

  @override
  void dispose() {
    _wordController.dispose();
    super.dispose();
  }

  Future<void> _submit(String uid) async {
    await ref.read(fruitChainRepositoryProvider).submitNext(
          code: widget.code,
          uid: uid,
          text: _wordController.text,
        );
    _wordController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(fruitChainRoundProvider(widget.code));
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
      gameId: 'fruitChain',
      title: '딸기 당근 수박…',
      isHost: widget.isHost,
      onEndGame: returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }
          if (round.phase == FruitChainPhase.finished) {
            return GameResultPanel(
              loserName: nicknameOf(round.loserUid ?? ''),
              isHost: widget.isHost,
              onReturnToLobby: returnToLobby,
              detail: round.chain.isNotEmpty ? round.chain.join(' ') : null,
            );
          }

          final isMyTurn = myUid == round.currentTurnUid;

          return GamePlayLayout(
            banner: TurnStatusBanner(
              isMyTurn: isMyTurn,
              headline: isMyTurn ? '당신 차례' : '${nicknameOf(round.currentTurnUid)}님 차례',
              actionHint: isMyTurn ? '다음 과일을 입력하세요' : '대기 중',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('현재 체인', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    child: Text(
                      round.chain.isEmpty ? '(아직 없음)' : round.chain.join(' '),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                ),
                if (isMyTurn) ...[
                  TextField(
                    controller: _wordController,
                    decoration: InputDecoration(
                      labelText: '다음 과일',
                      hintText: defaultFruitWords.join(', '),
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(myUid),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => _submit(myUid),
                    child: const Text('제출'),
                  ),
                ],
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
