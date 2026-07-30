import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'catch_mouse_repository.dart';
import 'catch_mouse_round.dart';

final catchMouseRepositoryProvider = Provider<CatchMouseRepository>((ref) {
  return CatchMouseRepository(firestore: ref.watch(firestoreProvider));
});

final catchMouseRoundProvider = StreamProvider.family<CatchMouseRound?, String>((ref, code) {
  return ref.watch(catchMouseRepositoryProvider).watchRound(code);
});
