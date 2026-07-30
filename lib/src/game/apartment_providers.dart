import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'apartment_repository.dart';
import 'apartment_round.dart';

final apartmentRepositoryProvider = Provider<ApartmentRepository>((ref) {
  return ApartmentRepository(firestore: ref.watch(firestoreProvider));
});

final apartmentRoundProvider = StreamProvider.family<ApartmentRound?, String>((ref, code) {
  return ref.watch(apartmentRepositoryProvider).watchRound(code);
});
