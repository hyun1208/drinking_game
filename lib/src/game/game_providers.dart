import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'card.dart';
import 'game_repository.dart';
import 'game_round.dart';
import 'round_result.dart';

final gameRepositoryProvider = Provider<GameRepository>((ref) {
  return GameRepository(firestore: ref.watch(firestoreProvider));
});

final gameRoundProvider = StreamProvider.family<GameRound?, String>((ref, code) {
  return ref.watch(gameRepositoryProvider).watchGameRound(code);
});

final gameCardsProvider = StreamProvider.family<List<GameCard>, String>((ref, code) {
  return ref.watch(gameRepositoryProvider).watchCards(code);
});

final gameHistoryProvider = StreamProvider.family<List<RoundResult>, String>((ref, code) {
  return ref.watch(gameRepositoryProvider).watchHistory(code);
});
