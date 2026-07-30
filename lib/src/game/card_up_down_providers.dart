import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'card_up_down_repository.dart';
import 'card_up_down_round.dart';

final cardUpDownRepositoryProvider = Provider<CardUpDownRepository>((ref) {
  return CardUpDownRepository(firestore: ref.watch(firestoreProvider));
});

final cardUpDownRoundProvider = StreamProvider.family<CardUpDownRound?, String>((ref, code) {
  return ref.watch(cardUpDownRepositoryProvider).watchRound(code);
});
