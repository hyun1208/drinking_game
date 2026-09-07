import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Optional override for non-web Google sign-in (tests / alternate flows).
typedef MobileGoogleSignIn = Future<UserCredential> Function(FirebaseAuth auth);

/// Builds a Google [AuthCredential] for sign-in or account linking (tests inject).
typedef GoogleCredentialFactory = Future<AuthCredential> Function();

class AuthRepository {
  AuthRepository({
    required FirebaseAuth firebaseAuth,
    MobileGoogleSignIn? mobileGoogleSignIn,
    GoogleCredentialFactory? googleCredentialFactory,
  })  : _firebaseAuth = firebaseAuth,
        _mobileGoogleSignIn = mobileGoogleSignIn,
        _googleCredentialFactory = googleCredentialFactory;

  final FirebaseAuth _firebaseAuth;
  final MobileGoogleSignIn? _mobileGoogleSignIn;
  final GoogleCredentialFactory? _googleCredentialFactory;
  bool _googleSignInInitialized = false;

  Stream<User?> authStateChanges() => _firebaseAuth.authStateChanges();

  User? get currentUser => _firebaseAuth.currentUser;

  Future<UserCredential> signInAnonymously() {
    return _firebaseAuth.signInAnonymously();
  }

  Future<UserCredential> signInWithGoogle() async {
    if (kIsWeb) {
      return _firebaseAuth.signInWithPopup(GoogleAuthProvider());
    }
    final mobileSignIn = _mobileGoogleSignIn;
    if (mobileSignIn != null) {
      return mobileSignIn(_firebaseAuth);
    }
    final credential = await _obtainGoogleCredential();
    return _firebaseAuth.signInWithCredential(credential);
  }

  /// Links Google to the current anonymous user, preserving [User.uid].
  Future<UserCredential> linkWithGoogle() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw StateError('로그인된 사용자가 없습니다.');
    }
    if (!user.isAnonymous) {
      throw StateError('이미 Google 계정에 연결되어 있습니다.');
    }
    if (kIsWeb) {
      return user.linkWithPopup(GoogleAuthProvider());
    }
    final credential = await _obtainGoogleCredential();
    return user.linkWithCredential(credential);
  }

  Future<AuthCredential> _obtainGoogleCredential() async {
    final factory = _googleCredentialFactory;
    if (factory != null) {
      return factory();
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
    return GoogleAuthProvider.credential(idToken: idToken);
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
