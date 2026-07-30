import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'mandu_repository.dart';
import 'mandu_round.dart';

final manduRepositoryProvider = Provider<ManduRepository>((ref) {
  return ManduRepository(firestore: ref.watch(firestoreProvider));
});

final manduRoundProvider = StreamProvider.family<ManduRound?, String>((ref, code) {
  return ref.watch(manduRepositoryProvider).watchRound(code);
});
