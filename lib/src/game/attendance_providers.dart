import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'attendance_repository.dart';
import 'attendance_round.dart';

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository(firestore: ref.watch(firestoreProvider));
});

final attendanceRoundProvider = StreamProvider.family<AttendanceRound?, String>((ref, code) {
  return ref.watch(attendanceRepositoryProvider).watchRound(code);
});
