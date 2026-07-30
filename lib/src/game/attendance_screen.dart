import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'attendance_providers.dart';
import 'attendance_round.dart';
import 'ui/game_play_scaffold.dart';
import 'ui/game_result_panel.dart';
import 'ui/nickname_lookup.dart';
import 'ui/turn_status_banner.dart';

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  String? _pointAtUid;
  String? _sayNameUid;

  void _returnToLobby() {
    ref.read(roomRepositoryProvider).updateStatus(
          code: widget.code,
          status: RoomStatus.waiting,
        );
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(attendanceRoundProvider(widget.code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final participants = ref.watch(roomParticipantsProvider(widget.code)).value ?? [];
    final nicknameOf = NicknameLookup(participants);

    return GamePlayScaffold(
      gameId: 'attendance',
      title: '출석부 게임',
      isHost: widget.isHost,
      onEndGame: _returnToLobby,
      body: roundAsync.when(
        data: (round) {
          if (round == null) {
            return const Center(child: Text('게임을 불러오는 중…'));
          }

          if (round.phase == AttendancePhase.finished) {
            final pointAt = round.lastPointAtUid;
            final sayName = round.lastSayNameUid;
            return GameResultPanel(
              loserName: nicknameOf(round.loserUid ?? ''),
              isHost: widget.isHost,
              onReturnToLobby: _returnToLobby,
              penaltyText: '지목과 이름이 같았습니다. 한 잔 마시기',
              detail: pointAt != null && sayName != null
                  ? '지목: ${nicknameOf(pointAt)} / 이름: ${nicknameOf(sayName)}'
                  : null,
            );
          }

          final isMyTurn = myUid == round.currentTurnUid;
          final needsResponse = round.pendingResponseUid == myUid;

          if (_pointAtUid != null && !round.order.contains(_pointAtUid)) {
            _pointAtUid = null;
          }
          if (_sayNameUid != null && !round.order.contains(_sayNameUid)) {
            _sayNameUid = null;
          }

          return GamePlayLayout(
            banner: TurnStatusBanner(
              isMyTurn: isMyTurn || needsResponse,
              roleLabel: needsResponse ? '호명됨' : null,
              headline: needsResponse
                  ? '당신이 호명됐어요'
                  : isMyTurn
                      ? '당신 차례'
                      : '${nicknameOf(round.currentTurnUid)}님 차례',
              actionHint: needsResponse
                  ? '응답 버튼을 누르세요'
                  : isMyTurn
                      ? '지목과 이름을 골라 제출하세요'
                      : '대기 중',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (round.lastPointAtUid != null && round.lastSayNameUid != null)
                  Text(
                    '직전: ${nicknameOf(round.lastPointAtUid!)} 지목, '
                    '${nicknameOf(round.lastSayNameUid!)} 이름',
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView(
                    children: [
                      for (final uid in round.order)
                        ListTile(
                          leading: Icon(
                            uid == round.currentTurnUid ? Icons.play_arrow : Icons.person,
                          ),
                          title: Text(nicknameOf.withMe(uid, myUid)),
                          trailing: round.pendingResponseUid == uid
                              ? const Chip(label: Text('응답 대기'))
                              : null,
                        ),
                    ],
                  ),
                ),
                if (needsResponse) ...[
                  ElevatedButton(
                    onPressed: () => ref.read(attendanceRepositoryProvider).respond(
                          code: widget.code,
                          uid: myUid,
                        ),
                    child: const Text('응답'),
                  ),
                  const SizedBox(height: 16),
                ],
                if (isMyTurn) ...[
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(
                      labelText: '지목',
                      border: OutlineInputBorder(),
                    ),
                    value: _pointAtUid,
                    items: [
                      for (final uid in round.order)
                        DropdownMenuItem(
                          value: uid,
                          child: Text(nicknameOf(uid)),
                        ),
                    ],
                    onChanged: (value) => setState(() => _pointAtUid = value),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(
                      labelText: '이름',
                      border: OutlineInputBorder(),
                    ),
                    value: _sayNameUid,
                    items: [
                      for (final uid in round.order)
                        DropdownMenuItem(
                          value: uid,
                          child: Text(nicknameOf(uid)),
                        ),
                    ],
                    onChanged: (value) => setState(() => _sayNameUid = value),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _pointAtUid != null && _sayNameUid != null
                        ? () async {
                            await ref.read(attendanceRepositoryProvider).submitMove(
                                  code: widget.code,
                                  uid: myUid,
                                  pointAtUid: _pointAtUid!,
                                  sayNameUid: _sayNameUid!,
                                );
                            if (mounted) {
                              setState(() {
                                _pointAtUid = null;
                                _sayNameUid = null;
                              });
                            }
                          }
                        : null,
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
