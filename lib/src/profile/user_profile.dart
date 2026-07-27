import 'package:cloud_firestore/cloud_firestore.dart';

import '../theme/app_theme_id.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.nickname,
    required this.googleDisplayName,
    required this.createdAt,
    required this.themeId,
    required this.isDarkMode,
    this.photoUrl,
  });

  final String uid;
  final String nickname;
  final String googleDisplayName;
  final String? photoUrl;
  final DateTime createdAt;
  final AppThemeId themeId;
  final bool isDarkMode;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> map) {
    return UserProfile(
      uid: uid,
      nickname: map['nickname'] as String,
      googleDisplayName: map['googleDisplayName'] as String,
      photoUrl: map['photoUrl'] as String?,
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      themeId: AppThemeId.values.byName(
        (map['themeId'] as String?) ?? AppThemeId.neonParty.name,
      ),
      isDarkMode: map['isDarkMode'] as bool? ?? true,
    );
  }
}
