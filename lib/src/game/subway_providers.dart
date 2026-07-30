import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'subway_repository.dart';
import 'subway_round.dart';

final subwayRepositoryProvider = Provider<SubwayRepository>((ref) {
  return SubwayRepository(firestore: ref.watch(firestoreProvider));
});

final subwayRoundProvider = StreamProvider.family<SubwayRound?, String>((ref, code) {
  return ref.watch(subwayRepositoryProvider).watchRound(code);
});
