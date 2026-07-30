import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/profile/user_profile.dart';
import 'package:drinking_game/src/theme/app_theme_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap parses a Firestore document map into a UserProfile', () {
    final createdAt = DateTime(2026, 1, 1);
    final map = {
      'nickname': '홍길동',
      'googleDisplayName': 'Gildong Hong',
      'photoUrl': 'https://example.com/photo.png',
      'createdAt': Timestamp.fromDate(createdAt),
    };

    final profile = UserProfile.fromMap('uid-1', map);

    expect(profile.uid, 'uid-1');
    expect(profile.nickname, '홍길동');
    expect(profile.googleDisplayName, 'Gildong Hong');
    expect(profile.photoUrl, 'https://example.com/photo.png');
    expect(profile.createdAt, createdAt);
  });

  test('fromMap parses the profile while createdAt is still a pending server timestamp', () {
    final profile = UserProfile.fromMap('uid-1', {
      'nickname': '홍길동',
      'googleDisplayName': 'Gildong Hong',
      'photoUrl': null,
      'createdAt': null,
    });

    expect(profile.nickname, '홍길동');
    expect(profile.createdAt, isNotNull);
  });

  test('fromMap allows a null photoUrl', () {
    final map = {
      'nickname': '홍길동',
      'googleDisplayName': 'Gildong Hong',
      'photoUrl': null,
      'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
    };

    final profile = UserProfile.fromMap('uid-1', map);

    expect(profile.photoUrl, isNull);
  });

  test('fromMap parses themeId and isDarkMode', () {
    final map = {
      'nickname': '홍길동',
      'googleDisplayName': 'Gildong Hong',
      'photoUrl': null,
      'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      'themeId': 'minimalClean',
      'isDarkMode': false,
    };

    final profile = UserProfile.fromMap('uid-1', map);

    expect(profile.themeId, AppThemeId.minimalClean);
    expect(profile.isDarkMode, isFalse);
  });

  test('fromMap defaults to neonParty dark when themeId/isDarkMode are absent', () {
    final map = {
      'nickname': '홍길동',
      'googleDisplayName': 'Gildong Hong',
      'photoUrl': null,
      'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
    };

    final profile = UserProfile.fromMap('uid-1', map);

    expect(profile.themeId, AppThemeId.neonParty);
    expect(profile.isDarkMode, isTrue);
  });
}
