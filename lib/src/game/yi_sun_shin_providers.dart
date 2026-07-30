import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'yi_sun_shin_repository.dart';
import 'yi_sun_shin_round.dart';

final yiSunShinRepositoryProvider = Provider<YiSunShinRepository>((ref) {
  return YiSunShinRepository(firestore: ref.watch(firestoreProvider));
});

final yiSunShinRoundProvider = StreamProvider.family<YiSunShinRound?, String>((ref, code) {
  return ref.watch(yiSunShinRepositoryProvider).watchRound(code);
});
