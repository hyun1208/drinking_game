import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'fruit_chain_repository.dart';
import 'fruit_chain_round.dart';

final fruitChainRepositoryProvider = Provider<FruitChainRepository>((ref) {
  return FruitChainRepository(firestore: ref.watch(firestoreProvider));
});

final fruitChainRoundProvider = StreamProvider.family<FruitChainRound?, String>((ref, code) {
  return ref.watch(fruitChainRepositoryProvider).watchRound(code);
});
