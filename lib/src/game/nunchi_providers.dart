import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'nunchi_repository.dart';
import 'nunchi_round.dart';

final nunchiRepositoryProvider = Provider<NunchiRepository>((ref) {
  return NunchiRepository(firestore: ref.watch(firestoreProvider));
});

final nunchiRoundProvider = StreamProvider.family<NunchiRound?, String>((ref, code) {
  return ref.watch(nunchiRepositoryProvider).watchRound(code);
});
