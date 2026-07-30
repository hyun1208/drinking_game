import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import '../room/room_providers.dart';
import 'up_down_repository.dart';
import 'up_down_round.dart';

final participantsProvider = roomParticipantsProvider;

final upDownRepositoryProvider = Provider<UpDownRepository>((ref) {
  return UpDownRepository(firestore: ref.watch(firestoreProvider));
});

final upDownRoundProvider = StreamProvider.family<UpDownRound?, String>((ref, code) {
  return ref.watch(upDownRepositoryProvider).watchRound(code);
});
