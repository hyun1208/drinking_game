import 'package:cloud_firestore/cloud_firestore.dart';

import '../theme/app_theme_id.dart';
import 'user_profile.dart';

class ProfileRepository {
  ProfileRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users => _firestore.collection('users');

  Future<void> createProfileIfNotExists({
    required String uid,
    required String nickname,
    String? googleDisplayName,
    String? photoUrl,
  }) async {
    final doc = _users.doc(uid);
    final snapshot = await doc.get();
    if (snapshot.exists) return;

    await doc.set({
      'nickname': nickname,
      'googleDisplayName': googleDisplayName,
      'photoUrl': photoUrl,
      'createdAt': FieldValue.serverTimestamp(),
      'themeId': AppThemeId.neonParty.name,
      'isDarkMode': true,
    });
  }

  Stream<UserProfile?> watchProfile(String uid) {
    return _users.doc(uid).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return UserProfile.fromMap(uid, snapshot.data()!);
    });
  }

  Future<void> updateNickname({required String uid, required String nickname}) {
    return _users.doc(uid).update({'nickname': nickname});
  }

  Future<void> updateTheme({
    required String uid,
    required AppThemeId themeId,
    required bool isDarkMode,
  }) {
    return _users.doc(uid).update({
      'themeId': themeId.name,
      'isDarkMode': isDarkMode,
    });
  }
}
