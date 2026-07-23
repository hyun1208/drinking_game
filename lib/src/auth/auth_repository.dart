import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AuthRepository {
  AuthRepository({required FirebaseAuth firebaseAuth}) : _firebaseAuth = firebaseAuth;

  final FirebaseAuth _firebaseAuth;

  Stream<User?> authStateChanges() => _firebaseAuth.authStateChanges();

  User? get currentUser => _firebaseAuth.currentUser;

  Future<UserCredential> signInWithGoogle() async {
    if (!kIsWeb) {
      throw UnsupportedError(
        '모바일 구글 로그인은 아직 지원되지 않습니다. 웹 배포 이후 추가될 예정입니다.',
      );
    }
    return _firebaseAuth.signInWithPopup(GoogleAuthProvider());
  }

  Future<void> signOut() => _firebaseAuth.signOut();
}
