import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'dj_chain_providers.dart';
import 'dj_chain_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

class DjChainScreen extends ConsumerStatefulWidget {
  const DjChainScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<DjChainScreen> createState() => _DjChainScreenState();
}

class _DjChainScreenState extends ConsumerState<DjChainScreen> {
  final _titleController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _submit(String uid) async {
    await ref.read(djChainRepositoryProvider).submitTitle(
          code: widget.code,
          uid: uid,
          title: _titleController.text,
        );
    _titleController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(djChainRoundProvider(widget.code));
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
      gameId: 'djChain',
      title: 'DJ 체인',
      isHost: widget.isHost,
      onEndGame: returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }
          if (round.phase == DjChainPhase.finished) {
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
              actionHint: isMyTurn ? '곡 제목을 입력하세요' : '대기 중',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('가수: ${round.artistName}', style: Theme.of(context).textTheme.titleLarge),
                if (round.usedTitles.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('사용된 곡 (${round.usedTitles.length})',
                      style: Theme.of(context).textTheme.titleSmall),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final title in round.usedTitles)
                          ListTile(
                            dense: true,
                            title: Text(title),
                          ),
                      ],
                    ),
                  ),
                ] else
                  const Spacer(),
                if (isMyTurn) ...[
                  TextField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: '곡 제목',
                      hintText: '노래 제목을 입력하세요',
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
