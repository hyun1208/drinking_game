import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'choseong_repository.dart';
import 'choseong_round.dart';
import 'round_result.dart';

final choseongRepositoryProvider = Provider<ChoseongRepository>((ref) {
  return ChoseongRepository(firestore: ref.watch(firestoreProvider));
});

final choseongRoundProvider = StreamProvider.family<ChoseongRound?, String>((ref, code) {
  return ref.watch(choseongRepositoryProvider).watchChoseongRound(code);
});

final choseongSolvedUidsProvider = StreamProvider.family<Set<String>, String>((ref, code) {
  return ref.watch(choseongRepositoryProvider).watchSolvedUids(code);
});

final choseongHistoryProvider = StreamProvider.family<List<RoundResult>, String>((ref, code) {
  return ref.watch(choseongRepositoryProvider).watchHistory(code);
});
