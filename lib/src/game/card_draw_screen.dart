import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'card.dart';
import 'game_providers.dart';
import 'game_repository.dart';
import 'game_round.dart';
import 'round_result.dart';

const _cardEmojiByDesignId = <String, String>{
  'design1': '🍺',
  'design2': '🎲',
  'design3': '🃏',
  'design4': '🥂',
};

String _cardEmoji(String designId) => _cardEmojiByDesignId[designId] ?? '🎴';

const _revealEmojis = ['🍺', '🎲', '🃏', '🥂', '🎉'];

class CardDrawScreen extends ConsumerStatefulWidget {
  const CardDrawScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<CardDrawScreen> createState() => _CardDrawScreenState();
}

class _CardDrawScreenState extends ConsumerState<CardDrawScreen> {
  Timer? _resolveTimer;
  bool _resolveAttempted = false;
  int? _ticksSinceAllPicked;

  @override
  void dispose() {
    _resolveTimer?.cancel();
    super.dispose();
  }

  void _scheduleResolveCheck(GameRound round) {
    _resolveTimer?.cancel();
    _resolveAttempted = false;
    _ticksSinceAllPicked = null;
    _resolveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_resolveAttempted) return;

      if (_ticksSinceAllPicked != null) {
        _ticksSinceAllPicked = _ticksSinceAllPicked! + 1;
        if (_ticksSinceAllPicked! >= 2) {
          _resolveAttempted = true;
          ref.read(gameRepositoryProvider).resolveRound(widget.code);
          return;
        }
      }

      final now = DateTime.now();
      if (now.isBefore(round.roundEndsAt)) return;
      final graceDeadline = round.roundEndsAt.add(const Duration(seconds: 8));
      final shouldAttempt = widget.isHost || now.isAfter(graceDeadline);
      if (shouldAttempt) {
        _resolveAttempted = true;
        ref.read(gameRepositoryProvider).resolveRound(widget.code);
      }
    });
  }

  void _onCardsUpdated(List<GameCard> cards) {
    final allPicked = cards.isNotEmpty && cards.every((card) => card.pickedByUid != null);
    if (allPicked) {
      _ticksSinceAllPicked ??= 0;
    } else {
      _ticksSinceAllPicked = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(gameRoundProvider(widget.code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';

    ref.listen(gameRoundProvider(widget.code), (previous, next) {
      final round = next.value;
      if (round != null && round.phase == GamePhase.picking) {
        _scheduleResolveCheck(round);
      } else {
        _resolveTimer?.cancel();
      }
    });

    ref.listen(gameCardsProvider(widget.code), (previous, next) {
      final cards = next.value;
      if (cards != null) {
        _onCardsUpdated(cards);
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('카드 뽑기'),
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
          if (round.phase == GamePhase.picking) {
            return _PickingView(code: widget.code, round: round, myUid: myUid);
          }
          return _RevealedView(code: widget.code, round: round);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) {
          debugPrint('CardDrawScreen error: $error');
          return Center(child: Text('오류: $error'));
        },
      ),
    );
  }
}

class _PickingView extends ConsumerStatefulWidget {
  const _PickingView({required this.code, required this.round, required this.myUid});

  final String code;
  final GameRound round;
  final String myUid;

  @override
  ConsumerState<_PickingView> createState() => _PickingViewState();
}

class _PickingViewState extends ConsumerState<_PickingView> {
  Timer? _ticker;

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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cardsAsync = ref.watch(gameCardsProvider(widget.code));
    final remaining = widget.round.roundEndsAt.difference(DateTime.now()).inSeconds;
    final cards = cardsAsync.value ?? const <GameCard>[];
    final allPicked = cards.isNotEmpty && cards.every((card) => card.pickedByUid != null);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            allPicked
                ? '모두 선택했습니다! 2초 후 결과를 공개합니다...'
                : '남은 시간: ${remaining > 0 ? remaining : 0}초',
          ),
        ),
        Expanded(
          child: cardsAsync.when(
            data: (cards) => GridView.count(
              crossAxisCount: 3,
              padding: const EdgeInsets.all(16),
              children: [
                for (final card in cards)
                  GestureDetector(
                    onTap: () async {
                      try {
                        await ref.read(gameRepositoryProvider).pickCard(
                              code: widget.code,
                              cardId: card.id,
                              uid: widget.myUid,
                            );
                      } on CardAlreadyPickedException {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('이미 선택된 카드입니다')),
                          );
                        }
                      } on ParticipantAlreadyPickedException {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('이미 카드를 선택하셨습니다')),
                          );
                        }
                      }
                    },
                    child: Card(
                      color: card.pickedByUid == null ? Colors.indigo : Colors.grey,
                      child: Center(
                        child: card.pickedByUid == null
                            ? Text(_cardEmoji(card.designId), style: const TextStyle(fontSize: 40))
                            : const Icon(Icons.lock, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) {
              debugPrint('CardDrawScreen cards error: $error');
              return Center(child: Text('오류: $error'));
            },
          ),
        ),
      ],
    );
  }
}

class _RevealedView extends ConsumerWidget {
  const _RevealedView({required this.code, required this.round});

  final String code;
  final GameRound round;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(gameHistoryProvider(code));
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
              child: Text('라운드 ${round.roundIndex} 결과'),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (var i = 0; i < entries.length; i++)
                    ListTile(
                      leading: Text(
                        _revealEmojis[i % _revealEmojis.length],
                        style: const TextStyle(fontSize: 28),
                      ),
                      title: Text(entries[i].nickname),
                      subtitle: Text(entries[i].missionText),
                    ),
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
                          : ref.read(gameRepositoryProvider).startNextRound(code),
                      child: Text(isLastRound ? '대기실로 돌아가기' : '다음 라운드'),
                    )
                  : const Text('게임선택자가 다음 단계를 진행할 때까지 기다려주세요.'),
            ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) {
        debugPrint('CardDrawScreen history error: $error');
        return Center(child: Text('오류: $error'));
      },
    );
  }
}
