import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../game/game_category_screen.dart';
import '../game/game_screen_router.dart';
import '../game/round_history_screen.dart';
import 'participant.dart';
import 'room.dart';
import 'room_providers.dart';

const roomLobbyRouteName = 'room-lobby';

class RoomLobbyScreen extends ConsumerStatefulWidget {
  const RoomLobbyScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<RoomLobbyScreen> createState() => _RoomLobbyScreenState();
}

class _RoomLobbyScreenState extends ConsumerState<RoomLobbyScreen> {
  Timer? _heartbeatTimer;

  @override
  void initState() {
    super.initState();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      final myUid = ref.read(authStateChangesProvider).value?.uid;
      if (myUid == null) return;
      final repo = ref.read(roomRepositoryProvider);
      repo.touchLastSeen(code: widget.code, uid: myUid);
      // Spec 6-3: only the host may prune / delete other participants under new rules.
      final room = ref.read(roomProvider(widget.code)).value;
      if (room != null && room.isHost(myUid)) {
        repo.pruneStaleParticipants(code: widget.code);
      }
    });
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final roomAsync = ref.watch(roomProvider(widget.code));

    ref.listen(isRoomParticipantProvider((widget.code, myUid)), (previous, next) {
      if (previous?.value == true && next.value == false) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });

    ref.listen(roomProvider(widget.code), (previous, next) {
      if (next is AsyncData<Room?> &&
          (next.value == null || next.value?.status == RoomStatus.ended)) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });

    return PopScope(
      canPop: false,
      child: roomAsync.when(
        data: (room) {
          if (room == null) {
            return Scaffold(
              appBar: AppBar(
                automaticallyImplyLeading: false,
                title: Text('방 코드: ${widget.code}'),
              ),
              body: const Center(child: Text('방이 삭제되었습니다.')),
            );
          }
          if (room.status == RoomStatus.playing) {
            return buildGameScreen(
              gameType: room.selectedGameType,
              code: widget.code,
              isHost: room.isHost(myUid),
            );
          }
          return Scaffold(
            appBar: AppBar(
              automaticallyImplyLeading: false,
              title: Text(room.roomName),
            ),
            body: _WaitingLobby(code: widget.code, room: room, myUid: myUid),
          );
        },
        loading: () => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
        error: (error, stack) {
          debugPrint('RoomLobbyScreen room stream error: $error');
          return Scaffold(
            body: Center(child: Text('오류: $error')),
          );
        },
      ),
    );
  }
}

Future<bool> _confirm(BuildContext context, String message) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('취소'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('확인'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

class _WaitingLobby extends ConsumerWidget {
  const _WaitingLobby({required this.code, required this.room, required this.myUid});

  final String code;
  final Room room;
  final String myUid;

  Widget? _buildTrailing(BuildContext context, WidgetRef ref, Participant participant) {
    final isHost = room.isHost(myUid);
    if (!isHost) return null;

    final isSelf = participant.uid == myUid;
    final canReceiveGameSelector = participant.uid != room.gameSelectorUid;

    final icons = <Widget>[
      if (canReceiveGameSelector)
        IconButton(
          icon: const Icon(Icons.swap_horiz),
          tooltip: isSelf ? '게임 선택권 회수' : '게임 선택권 위임',
          onPressed: () => ref.read(roomRepositoryProvider).delegateGameSelector(
                code: code,
                gameSelectorUid: participant.uid,
              ),
        ),
      if (!isSelf) ...[
        IconButton(
          icon: const Icon(Icons.workspace_premium),
          tooltip: '방장 위임',
          onPressed: () async {
            final confirmed = await _confirm(
              context,
              '${participant.nickname}님에게 방장 권한을 넘기시겠어요?',
            );
            if (!confirmed) return;
            await ref
                .read(roomRepositoryProvider)
                .transferHost(code: code, newHostUid: participant.uid);
          },
        ),
        IconButton(
          icon: const Icon(Icons.person_remove),
          tooltip: '강퇴',
          onPressed: () => ref
              .read(roomRepositoryProvider)
              .removeParticipant(code: code, uid: participant.uid),
        ),
      ],
    ];

    if (icons.isEmpty) return null;
    return Row(mainAxisSize: MainAxisSize.min, children: icons);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final participantsAsync = ref.watch(roomParticipantsProvider(code));
    final isHost = room.isHost(myUid);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('참가 코드: $code'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => RoundHistoryScreen(code: code)),
                );
              },
              child: const Text('이전 결과 보기'),
            ),
          ),
        ),
        Expanded(
          child: participantsAsync.when(
            data: (participants) => ListView(
              children: [
                for (final participant in participants)
                  ListTile(
                    title: Text(participant.nickname),
                    subtitle: Text(
                      [
                        if (participant.uid == room.hostUid) '방장',
                        if (participant.uid == room.gameSelectorUid) '게임 선택자',
                      ].join(' · '),
                    ),
                    trailing: _buildTrailing(context, ref, participant),
                  ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) {
              debugPrint('RoomLobbyScreen participants stream error: $error');
              return Center(child: Text('오류: $error'));
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              OutlinedButton(
                onPressed: () async {
                  final confirmed = await _confirm(
                    context,
                    isHost ? '정말 이 방을 삭제하시겠어요? 되돌릴 수 없습니다.' : '정말 나가시겠어요?',
                  );
                  if (!confirmed) return;
                  try {
                    if (isHost) {
                      await ref.read(roomRepositoryProvider).deleteRoom(code: code);
                    } else {
                      await ref
                          .read(roomRepositoryProvider)
                          .removeParticipant(code: code, uid: myUid);
                    }
                    if (context.mounted) {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(isHost ? '방 삭제에 실패했습니다: $e' : '나가기에 실패했습니다: $e')),
                      );
                    }
                  }
                },
                child: Text(isHost ? '방 삭제' : '나가기'),
              ),
              if (room.gameSelectorUid == myUid)
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => GameCategoryScreen(code: code)),
                    );
                  },
                  child: const Text('게임 시작'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
