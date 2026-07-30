import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'subway_providers.dart';
import 'subway_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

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
    final nicknameOf = NicknameLookup(participants);

    void returnToLobby() {
      ref.read(roomRepositoryProvider).updateStatus(
            code: widget.code,
            status: RoomStatus.waiting,
          );
    }

    return GamePlayScaffold(
      gameId: 'subway',
      title: '지하철 게임',
      isHost: widget.isHost,
      onEndGame: returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }
          if (round.phase == SubwayPhase.finished) {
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
              actionHint: isMyTurn ? '역 이름을 입력하세요' : '대기 중',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('노선: ${round.lineName}', style: Theme.of(context).textTheme.titleMedium),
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
