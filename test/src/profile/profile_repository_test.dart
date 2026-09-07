import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/profile/profile_repository.dart';
import 'package:drinking_game/src/theme/app_theme_id.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProfileRepository', () {
    test('createProfileIfNotExists creates a new profile document', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = ProfileRepository(firestore: firestore);

      await repository.createProfileIfNotExists(
        uid: 'uid-1',
        nickname: 'Gildong Hong',
        googleDisplayName: 'Gildong Hong',
        photoUrl: 'https://example.com/photo.png',
      );

      final snapshot = await firestore.collection('users').doc('uid-1').get();
      expect(snapshot.exists, isTrue);
      expect(snapshot.get('nickname'), 'Gildong Hong');
      expect(snapshot.get('googleDisplayName'), 'Gildong Hong');
    });

    test('createProfileIfNotExists accepts nickname without googleDisplayName', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = ProfileRepository(firestore: firestore);

      await repository.createProfileIfNotExists(
        uid: 'uid-anon',
        nickname: '술고래',
      );

      final snapshot = await firestore.collection('users').doc('uid-anon').get();
      expect(snapshot.get('nickname'), '술고래');
      expect(snapshot.get('googleDisplayName'), isNull);
    });

    test('createProfileIfNotExists does not overwrite an existing profile', () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('users').doc('uid-1').set({
        'nickname': '커스텀닉네임',
        'googleDisplayName': 'Gildong Hong',
        'photoUrl': null,
        'createdAt': FieldValue.serverTimestamp(),
      });
      final repository = ProfileRepository(firestore: firestore);

      await repository.createProfileIfNotExists(
        uid: 'uid-1',
        nickname: 'Gildong Hong',
        googleDisplayName: 'Gildong Hong',
      );

      final snapshot = await firestore.collection('users').doc('uid-1').get();
      expect(snapshot.get('nickname'), '커스텀닉네임');
    });

    test('watchProfile emits null when the profile does not exist', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = ProfileRepository(firestore: firestore);

      final profile = await repository.watchProfile('missing-uid').first;

      expect(profile, isNull);
    });

    test('watchProfile emits the profile after it is created', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = ProfileRepository(firestore: firestore);
      await repository.createProfileIfNotExists(
        uid: 'uid-1',
        nickname: 'Gildong Hong',
        googleDisplayName: 'Gildong Hong',
      );

      final profile = await repository.watchProfile('uid-1').first;

      expect(profile?.nickname, 'Gildong Hong');
    });

    test('updateNickname changes only the nickname field', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = ProfileRepository(firestore: firestore);
      await repository.createProfileIfNotExists(
        uid: 'uid-1',
        nickname: 'Gildong Hong',
        googleDisplayName: 'Gildong Hong',
      );

      await repository.updateNickname(uid: 'uid-1', nickname: '새닉네임');

      final snapshot = await firestore.collection('users').doc('uid-1').get();
      expect(snapshot.get('nickname'), '새닉네임');
      expect(snapshot.get('googleDisplayName'), 'Gildong Hong');
    });

    test('createProfileIfNotExists defaults themeId to neonParty and isDarkMode to true', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = ProfileRepository(firestore: firestore);

      await repository.createProfileIfNotExists(
        uid: 'uid-1',
        nickname: 'Gildong Hong',
        googleDisplayName: 'Gildong Hong',
      );

      final snapshot = await firestore.collection('users').doc('uid-1').get();
      expect(snapshot.get('themeId'), 'neonParty');
      expect(snapshot.get('isDarkMode'), isTrue);
    });

    test('updateTheme changes themeId and isDarkMode', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = ProfileRepository(firestore: firestore);
      await repository.createProfileIfNotExists(
        uid: 'uid-1',
        nickname: 'Gildong Hong',
        googleDisplayName: 'Gildong Hong',
      );

      await repository.updateTheme(
        uid: 'uid-1',
        themeId: AppThemeId.minimalClean,
        isDarkMode: false,
      );

      final snapshot = await firestore.collection('users').doc('uid-1').get();
      expect(snapshot.get('themeId'), 'minimalClean');
      expect(snapshot.get('isDarkMode'), isFalse);
    });
  });
}
