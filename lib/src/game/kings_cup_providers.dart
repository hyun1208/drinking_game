import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'kings_cup_repository.dart';
import 'kings_cup_round.dart';

final kingsCupRepositoryProvider = Provider<KingsCupRepository>((ref) {
  return KingsCupRepository(firestore: ref.watch(firestoreProvider));
});

final kingsCupRoundProvider = StreamProvider.family<KingsCupRound?, String>((ref, code) {
  return ref.watch(kingsCupRepositoryProvider).watchRound(code);
});
