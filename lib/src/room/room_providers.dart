import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'participant.dart';
import 'room.dart';
import 'room_repository.dart';

final roomRepositoryProvider = Provider<RoomRepository>((ref) {
  return RoomRepository(firestore: ref.watch(firestoreProvider));
});

final roomProvider = StreamProvider.family<Room?, String>((ref, code) {
  return ref.watch(roomRepositoryProvider).watchRoom(code);
});

final roomParticipantsProvider = StreamProvider.family<List<Participant>, String>((ref, code) {
  return ref.watch(roomRepositoryProvider).watchParticipants(code);
});

final isRoomParticipantProvider = StreamProvider.family<bool, (String code, String uid)>((ref, member) {
  return ref.watch(roomRepositoryProvider).watchIsParticipant(member.$1, member.$2);
});

final waitingRoomsProvider = StreamProvider<List<Room>>((ref) {
  return ref.watch(roomRepositoryProvider).watchWaitingRooms();
});
