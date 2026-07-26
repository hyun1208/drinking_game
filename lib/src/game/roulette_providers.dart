import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'roulette_repository.dart';
import 'roulette_round.dart';

final rouletteRepositoryProvider = Provider<RouletteRepository>((ref) {
  return RouletteRepository(firestore: ref.watch(firestoreProvider));
});

final rouletteRoundProvider = StreamProvider.family<RouletteRound?, String>((ref, code) {
  return ref.watch(rouletteRepositoryProvider).watchRouletteRound(code);
});
