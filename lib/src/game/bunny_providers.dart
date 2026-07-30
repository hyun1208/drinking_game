import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'bunny_repository.dart';
import 'bunny_round.dart';

final bunnyRepositoryProvider = Provider<BunnyRepository>((ref) {
  return BunnyRepository(firestore: ref.watch(firestoreProvider));
});

final bunnyRoundProvider = StreamProvider.family<BunnyRound?, String>((ref, code) {
  return ref.watch(bunnyRepositoryProvider).watchRound(code);
});
