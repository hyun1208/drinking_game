import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'baskin31_repository.dart';
import 'baskin31_round.dart';

final baskin31RepositoryProvider = Provider<Baskin31Repository>((ref) {
  return Baskin31Repository(firestore: ref.watch(firestoreProvider));
});

final baskin31RoundProvider = StreamProvider.family<Baskin31Round?, String>((ref, code) {
  return ref.watch(baskin31RepositoryProvider).watchRound(code);
});
