import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'subway_providers.dart';
import 'subway_round.dart';

class SubwayScreen extends ConsumerStatefulWidget {
  const SubwayScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<SubwayScreen> createState() => _SubwayScreenState();
}

class _SubwayScreenState extends ConsumerState<SubwayScreen> {
  final _stationController = TextEditingController();

  @override
  void dispose() {
    _stationController.dispose();
    super.dispose();
  }

  Future<void> _submit(String uid) async {
    final text = _stationController.text;
    if (text.trim().isEmpty) return;
    await ref.read(subwayRepositoryProvider).submitStation(
          code: widget.code,
          uid: uid,
          stationName: text,
        );
    _stationController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(subwayRoundProvider(widget.code));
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
        title: const Text('지하철 게임'),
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
          if (round.phase == SubwayPhase.finished) {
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
                Text('노선: ${round.lineName}', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 16),
                Text('현재 턴: ${nicknameOf(round.currentTurnUid)}'),
                const SizedBox(height: 16),
                Text('지나간 역', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Expanded(
                  child: round.usedStations.isEmpty
                      ? const Center(child: Text('아직 없음'))
                      : ListView.builder(
                          itemCount: round.usedStations.length,
                          itemBuilder: (context, index) {
                            return ListTile(
                              dense: true,
                              leading: Text('${index + 1}.'),
                              title: Text(round.usedStations[index]),
                            );
                          },
                        ),
                ),
                if (isMyTurn) ...[
                  TextField(
                    controller: _stationController,
                    decoration: const InputDecoration(
                      labelText: '역 이름',
                      border: OutlineInputBorder(),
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
                  const Center(child: Text('다른 참가자의 턴입니다.')),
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
