import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'dj_chain_repository.dart';
import 'dj_chain_round.dart';

final djChainRepositoryProvider = Provider<DjChainRepository>((ref) {
  return DjChainRepository(firestore: ref.watch(firestoreProvider));
});

final djChainRoundProvider = StreamProvider.family<DjChainRound?, String>((ref, code) {
  return ref.watch(djChainRepositoryProvider).watchRound(code);
});
