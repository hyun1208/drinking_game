import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_repository.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(firebaseAuth: ref.watch(firebaseAuthProvider));
});

final authStateChangesProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

/// Nickname chosen on the entry screen before [signInAnonymously] completes.
/// Cleared after profile creation. Google users ignore this (use displayName).
class PendingNickname extends Notifier<String?> {
  @override
  String? build() => null;

  void setNickname(String? value) => state = value;
}

final pendingNicknameProvider =
    NotifierProvider<PendingNickname, String?>(PendingNickname.new);
