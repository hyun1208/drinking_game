import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'default_fruit_chain.dart';
import 'fruit_chain_providers.dart';
import 'fruit_chain_round.dart';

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

    String nicknameOf(String uid) {
      for (final p in participants) {
        if (p.uid == uid) return p.nickname;
      }
      return uid;
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('딸기 당근 수박…'),
        actions: [
          if (widget.isHost)
            TextButton(
              onPressed: () => ref
                  .read(roomRepositoryProvider)
                  .updateStatus(code: widget.code, status: RoomStatus.waiting),
              child: const Text('게임 종료'),
            ),
        ],
      ),
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }
          if (round.phase == FruitChainPhase.finished) {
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
                  if (round.chain.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      round.chain.join(' '),
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (widget.isHost) ...[
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () => ref
                          .read(roomRepositoryProvider)
                          .updateStatus(code: widget.code, status: RoomStatus.waiting),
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
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('현재 턴: ${nicknameOf(round.currentTurnUid)}'),
                const SizedBox(height: 16),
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
                ] else
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text('다른 참가자의 턴입니다.', textAlign: TextAlign.center),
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
