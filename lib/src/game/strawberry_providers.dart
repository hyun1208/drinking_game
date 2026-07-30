import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'strawberry_repository.dart';
import 'strawberry_round.dart';

final strawberryRepositoryProvider = Provider<StrawberryRepository>((ref) {
  return StrawberryRepository(firestore: ref.watch(firestoreProvider));
});

final strawberryRoundProvider = StreamProvider.family<StrawberryRound?, String>((ref, code) {
  return ref.watch(strawberryRepositoryProvider).watchRound(code);
});
