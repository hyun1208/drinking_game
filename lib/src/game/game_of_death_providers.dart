import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'game_of_death_repository.dart';
import 'game_of_death_round.dart';

final gameOfDeathRepositoryProvider = Provider<GameOfDeathRepository>((ref) {
  return GameOfDeathRepository(firestore: ref.watch(firestoreProvider));
});

final gameOfDeathRoundProvider = StreamProvider.family<GameOfDeathRound?, String>((ref, code) {
  return ref.watch(gameOfDeathRepositoryProvider).watchRound(code);
});
