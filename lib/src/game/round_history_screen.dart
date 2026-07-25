import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'game_providers.dart';

class RoundHistoryScreen extends ConsumerWidget {
  const RoundHistoryScreen({required this.code, super.key});

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(gameHistoryProvider(code));

    return Scaffold(
      appBar: AppBar(title: const Text('이전 결과 보기')),
      body: historyAsync.when(
        data: (history) {
          if (history.isEmpty) {
            return const Center(child: Text('아직 결과가 없습니다.'));
          }
          return ListView(
            children: [
              for (final round in history) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text(
                    '라운드 ${round.roundIndex}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                for (final entry in round.entries)
                  ListTile(title: Text(entry.nickname), subtitle: Text(entry.missionText)),
              ],
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) {
          debugPrint('RoundHistoryScreen error: $error');
          return Center(child: Text('오류: $error'));
        },
      ),
    );
  }
}
