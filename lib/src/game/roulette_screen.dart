import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'roulette_providers.dart';
import 'roulette_round.dart';

class RouletteScreen extends ConsumerStatefulWidget {
  const RouletteScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<RouletteScreen> createState() => _RouletteScreenState();
}

class _RouletteScreenState extends ConsumerState<RouletteScreen> {
  Timer? _suspenseTimer;
  int? _suspenseTicksRemaining;
  int? _suspenseForRoundIndex;

  @override
  void dispose() {
    _suspenseTimer?.cancel();
    super.dispose();
  }

  void _startSuspense(int roundIndex) {
    if (_suspenseForRoundIndex == roundIndex) return;
    _suspenseTimer?.cancel();
    _suspenseForRoundIndex = roundIndex;
    _suspenseTicksRemaining = 2;
    _suspenseTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        _suspenseTicksRemaining = (_suspenseTicksRemaining ?? 0) - 1;
      });
      if (_suspenseTicksRemaining! <= 0) {
        _suspenseTimer?.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(rouletteRoundProvider(widget.code));

    ref.listen(rouletteRoundProvider(widget.code), (previous, next) {
      final round = next.value;
      if (round != null && round.phase == RoulettePhase.revealed) {
        _startSuspense(round.roundIndex);
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('룰렛'),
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
          if (round.phase == RoulettePhase.idle) {
            return _IdleView(code: widget.code);
          }
          final showingSuspense = _suspenseForRoundIndex == round.roundIndex &&
              (_suspenseTicksRemaining ?? 0) > 0;
          if (showingSuspense) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('🎲', style: TextStyle(fontSize: 48)),
                  SizedBox(height: 8),
                  Text('두구두구두구...'),
                ],
              ),
            );
          }
          return _RevealedView(code: widget.code, round: round);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) {
          debugPrint('RouletteScreen error: $error');
          return Center(child: Text('오류: $error'));
        },
      ),
    );
  }
}

class _IdleView extends ConsumerWidget {
  const _IdleView({required this.code});

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final isGameSelector = ref.watch(roomProvider(code)).value?.gameSelectorUid == myUid;

    return Center(
      child: isGameSelector
          ? ElevatedButton.icon(
              onPressed: () => ref.read(rouletteRepositoryProvider).spin(code),
              icon: const Text('🎯', style: TextStyle(fontSize: 20)),
              label: const Text('돌리기'),
            )
          : const Text('게임선택자가 돌리기를 누르면 시작됩니다.'),
    );
  }
}

class _RevealedView extends ConsumerWidget {
  const _RevealedView({required this.code, required this.round});

  final String code;
  final RouletteRound round;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final isGameSelector = ref.watch(roomProvider(code)).value?.gameSelectorUid == myUid;
    final isLastRound = round.roundIndex >= round.totalRounds;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Text('🎉', style: TextStyle(fontSize: 40)),
              Text('당첨: ${round.resultNickname}'),
              Text(round.resultMissionText ?? ''),
            ],
          ),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.all(16),
          child: isGameSelector
              ? ElevatedButton(
                  onPressed: () => isLastRound
                      ? ref
                          .read(roomRepositoryProvider)
                          .updateStatus(code: code, status: RoomStatus.waiting)
                      : ref.read(rouletteRepositoryProvider).startNextRound(code),
                  child: Text(isLastRound ? '대기실로 돌아가기' : '다음 라운드'),
                )
              : const Text('게임선택자가 다음 단계를 진행할 때까지 기다려주세요.'),
        ),
      ],
    );
  }
}
