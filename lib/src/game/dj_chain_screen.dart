import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'dj_chain_providers.dart';
import 'dj_chain_round.dart';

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

    String nicknameOf(String uid) {
      for (final p in participants) {
        if (p.uid == uid) return p.nickname;
      }
      return uid;
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('DJ 체인'),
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
          if (round.phase == DjChainPhase.finished) {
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
                Text('가수: ${round.artistName}', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text('현재 턴: ${nicknameOf(round.currentTurnUid)}'),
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
