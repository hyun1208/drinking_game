import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'son_byeong_ho_repository.dart';
import 'son_byeong_ho_round.dart';

final sonByeongHoRepositoryProvider = Provider<SonByeongHoRepository>((ref) {
  return SonByeongHoRepository(firestore: ref.watch(firestoreProvider));
});

final sonByeongHoRoundProvider = StreamProvider.family<SonByeongHoRound?, String>((ref, code) {
  return ref.watch(sonByeongHoRepositoryProvider).watchRound(code);
});
