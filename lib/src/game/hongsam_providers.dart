import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'hongsam_repository.dart';
import 'hongsam_round.dart';

final hongsamRepositoryProvider = Provider<HongsamRepository>((ref) {
  return HongsamRepository(firestore: ref.watch(firestoreProvider));
});

final hongsamRoundProvider = StreamProvider.family<HongsamRound?, String>((ref, code) {
  return ref.watch(hongsamRepositoryProvider).watchRound(code);
});
