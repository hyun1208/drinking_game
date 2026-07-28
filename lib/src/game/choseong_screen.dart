import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/participant.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'choseong_providers.dart';
import 'choseong_round.dart';
import 'choseong_word.dart';
import 'round_result.dart';

class ChoseongScreen extends ConsumerStatefulWidget {
  const ChoseongScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<ChoseongScreen> createState() => _ChoseongScreenState();
}

class _ChoseongScreenState extends ConsumerState<ChoseongScreen> {
  Timer? _resolveTimer;
  bool _resolveAttempted = false;
  int? _ticksSinceAllSolved;

  @override
  void dispose() {
    _resolveTimer?.cancel();
    super.dispose();
  }

  void _scheduleResolveCheck(ChoseongRound round) {
    _resolveTimer?.cancel();
    _resolveAttempted = false;
    _ticksSinceAllSolved = null;
    _resolveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_resolveAttempted) return;

      if (_ticksSinceAllSolved != null) {
        _ticksSinceAllSolved = _ticksSinceAllSolved! + 1;
        if (_ticksSinceAllSolved! >= 2) {
          _resolveAttempted = true;
          ref.read(choseongRepositoryProvider).resolveRound(widget.code);
          return;
        }
      }

      final now = DateTime.now();
      if (now.isBefore(round.roundEndsAt)) return;
      final graceDeadline = round.roundEndsAt.add(const Duration(seconds: 8));
      final shouldAttempt = widget.isHost || now.isAfter(graceDeadline);
      if (shouldAttempt) {
        _resolveAttempted = true;
        ref.read(choseongRepositoryProvider).resolveRound(widget.code);
      }
    });
  }

  void _onProgressUpdated(int participantCount, int solvedCount) {
    final allSolved = participantCount > 0 && solvedCount >= participantCount;
    if (allSolved) {
      _ticksSinceAllSolved ??= 0;
    } else {
      _ticksSinceAllSolved = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(choseongRoundProvider(widget.code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';

    ref.listen(choseongRoundProvider(widget.code), (previous, next) {
      final round = next.value;
      if (round != null && round.phase == ChoseongPhase.guessing) {
        _scheduleResolveCheck(round);
      } else {
        _resolveTimer?.cancel();
      }
    });

    ref.listen(choseongSolvedUidsProvider(widget.code), (previous, next) {
      final solvedUids = next.value;
      if (solvedUids == null) return;
      final participants = ref.read(roomParticipantsProvider(widget.code)).value ?? const [];
      _onProgressUpdated(participants.length, solvedUids.length);
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('훈민정음'),
        actions: [
          if (widget.isHost)
            TextButton(
              onPressed: () => ref
                  .read(roomRepositoryProvider)
                  .updateStatus(code: widget.code, status: RoomStatus.waiting),
              child: const Text('게임 종료', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: roundAsync.when(
        data: (round) {
          if (round == null) return const Center(child: CircularProgressIndicator());
          if (round.phase == ChoseongPhase.guessing) {
            return _GuessingView(code: widget.code, round: round, myUid: myUid);
          }
          return _RevealedView(code: widget.code, round: round);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) {
          debugPrint('ChoseongScreen error: $error');
          return Center(child: Text('오류: $error'));
        },
      ),
    );
  }
}

class _GuessingView extends ConsumerStatefulWidget {
  const _GuessingView({required this.code, required this.round, required this.myUid});

  final String code;
  final ChoseongRound round;
  final String myUid;

  @override
  ConsumerState<_GuessingView> createState() => _GuessingViewState();
}

class _GuessingViewState extends ConsumerState<_GuessingView> {
  Timer? _ticker;
  final _guessController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _guessController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final guess = _guessController.text;
    if (guess.trim().isEmpty) return;
    final isCorrect = await ref.read(choseongRepositoryProvider).submitGuess(
          code: widget.code,
          uid: widget.myUid,
          guessText: guess,
        );
    if (!mounted) return;
    if (isCorrect) {
      _guessController.clear();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('오답입니다')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final participantsAsync = ref.watch(roomParticipantsProvider(widget.code));
    final solvedUidsAsync = ref.watch(choseongSolvedUidsProvider(widget.code));
    final participants = participantsAsync.value ?? const <Participant>[];
    final solvedUids = solvedUidsAsync.value ?? const <String>{};
    final remaining = widget.round.roundEndsAt.difference(DateTime.now()).inSeconds;
    final mySolved = solvedUids.contains(widget.myUid);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text('남은 시간: ${remaining > 0 ? remaining : 0}초'),
          const SizedBox(height: 24),
          Text(
            choseongOf(widget.round.word),
            style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          if (!mySolved)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _guessController,
                    decoration: const InputDecoration(labelText: '정답 입력'),
                    onSubmitted: (_) => _submit(),
                  ),
                ),
                TextButton(onPressed: _submit, child: const Text('제출')),
              ],
            )
          else
            const Text('정답을 맞혔습니다! 다른 사람을 기다려주세요.'),
          const SizedBox(height: 24),
          Expanded(
            child: ListView(
              children: [
                for (final participant in participants)
                  ListTile(
                    title: Text(participant.nickname),
                    trailing: solvedUids.contains(participant.uid)
                        ? const Icon(Icons.check, color: Colors.green)
                        : null,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RevealedView extends ConsumerWidget {
  const _RevealedView({required this.code, required this.round});

  final String code;
  final ChoseongRound round;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(choseongHistoryProvider(code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final isGameSelector = ref.watch(roomProvider(code)).value?.gameSelectorUid == myUid;
    final isLastRound = round.roundIndex >= round.totalRounds;

    return historyAsync.when(
      data: (history) {
        final matches = history.where((r) => r.roundIndex == round.roundIndex).toList();
        final entries = matches.isEmpty ? const <MissionEntry>[] : matches.first.entries;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text('정답: ${round.word}'),
                  Text('라운드 ${round.roundIndex} 결과'),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final entry in entries)
                    ListTile(title: Text(entry.nickname), subtitle: Text(entry.missionText)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: isGameSelector
                  ? ElevatedButton(
                      onPressed: () => isLastRound
                          ? ref
                              .read(roomRepositoryProvider)
                              .updateStatus(code: code, status: RoomStatus.waiting)
                          : ref.read(choseongRepositoryProvider).startNextRound(code),
                      child: Text(isLastRound ? '대기실로 돌아가기' : '다음 라운드'),
                    )
                  : const Text('게임선택자가 다음 단계를 진행할 때까지 기다려주세요.'),
            ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) {
        debugPrint('ChoseongScreen history error: $error');
        return Center(child: Text('오류: $error'));
      },
    );
  }
}
