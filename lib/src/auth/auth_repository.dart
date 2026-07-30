import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Optional override for non-web Google sign-in (tests / alternate flows).
typedef MobileGoogleSignIn = Future<UserCredential> Function(FirebaseAuth auth);

class AuthRepository {
  AuthRepository({
    required FirebaseAuth firebaseAuth,
    MobileGoogleSignIn? mobileGoogleSignIn,
  })  : _firebaseAuth = firebaseAuth,
        _mobileGoogleSignIn = mobileGoogleSignIn;

  final FirebaseAuth _firebaseAuth;
  final MobileGoogleSignIn? _mobileGoogleSignIn;
  bool _googleSignInInitialized = false;

  Stream<User?> authStateChanges() => _firebaseAuth.authStateChanges();

  User? get currentUser => _firebaseAuth.currentUser;

  Future<UserCredential> signInWithGoogle() async {
    if (kIsWeb) {
      return _firebaseAuth.signInWithPopup(GoogleAuthProvider());
    }
    final mobileSignIn = _mobileGoogleSignIn;
    if (mobileSignIn != null) {
      return mobileSignIn(_firebaseAuth);
    }
    if (!_googleSignInInitialized) {
      await GoogleSignIn.instance.initialize();
      _googleSignInInitialized = true;
    }
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw StateError('Google ID 토큰을 받지 못했습니다.');
    }
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    return _firebaseAuth.signInWithCredential(credential);
  }

  Future<void> signOut() async {
    if (!kIsWeb) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Ignore if Google Sign-In was never initialized.
      }
    }
    await _firebaseAuth.signOut();
  }
}
