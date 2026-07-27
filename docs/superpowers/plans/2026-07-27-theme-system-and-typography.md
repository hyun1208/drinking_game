# 테마 시스템 & 타이포그래피 구현 계획 (Plan 8)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 사용자가 설정(프로필) 화면에서 "네온 파티"/"미니멀 클린" 두 테마 중 하나를 고르고, 다크/라이트 모드를 테마와 별도로 토글할 수 있게 한다. 선택은 계정(Firestore `users/{uid}`)에 저장되어 어느 기기로 로그인해도 유지된다. 손글씨풍 제목 서체(Gaegu) + 노토산스(Noto Sans KR) 본문 서체를 모든 테마에 공통 적용한다.

**Architecture:** 순수 Dart 계층(`AppThemeId` enum)과 Flutter 의존 계층(`buildAppTheme()`)을 분리해 리포지토리 레이어가 Flutter Material을 import하지 않도록 유지한다. `UserProfile`/`ProfileRepository`에 `themeId`/`isDarkMode` 필드를 추가하고, 이를 읽어 실제 `ThemeData`를 계산하는 `activeThemeDataProvider`를 만든다. `ProfileScreen`에 테마 선택 UI를 추가하고, `DrinkingGameApp`(`lib/src/app.dart`)이 이 provider를 `MaterialApp.theme`에 연결한다.

**Tech Stack:** Flutter, flutter_riverpod, cloud_firestore, 신규 패키지 `google_fonts`.

## Global Constraints

- 테마는 정확히 2개: `neonParty`(네온 파티), `minimalClean`(미니멀 클린).
- 다크/라이트는 테마와 완전히 독립적으로 토글 가능 — 4가지 조합(`neonParty`+dark, `neonParty`+light, `minimalClean`+dark, `minimalClean`+light) 모두 지원.
- 색상값(정확히 이 값 사용):
  - `neonParty` dark: 배경 `#131018`, secondary(시안) `#3EE6E0`, tertiary(퍼플) `#8B3EFF`, seed/primary `#FF3EA5`
  - `neonParty` light: 배경 `#F5F0FA`, secondary/tertiary/seed 동일
  - `minimalClean` dark: 배경 `#242220`, secondary(그레이) `#8A8580`, tertiary(네이비) `#2E3192`, seed/primary `#E8603C`
  - `minimalClean` light: 배경 `#FAF7F2`, secondary/tertiary/seed 동일
- 서체: 제목류(display/headline/titleLarge)는 Gaegu, 본문/캡션류는 Noto Sans KR — 두 테마 모두 동일.
- 테마 선택은 **계정에 저장**한다(기기별 저장 아님) — `users/{uid}` 문서의 `themeId`(String)/`isDarkMode`(bool) 필드.
- `themeId`/`isDarkMode` 필드가 없는 기존 프로필(이 기능 배포 이전 생성)은 `neonParty`+dark로 기본 처리한다(크래시 금지).
- 이번 계획은 **브랜딩(앱 이름 변경)은 다루지 않는다** — `MaterialApp(title: '술게임', ...)`은 그대로 둔다. 다음 계획(브랜딩)에서 바꾼다.
- google_fonts는 런타임에 폰트 파일을 내려받는 방식이라, **자동화 테스트에서는 실제 위젯 렌더링으로 폰트를 검증하지 않는다**(네트워크 의존 없이 순수 `ThemeData`/`TextStyle` 객체 비교로만 검증) — 실제 렌더링 확인은 수동 검증(Task 6)에서 한다.

## File Structure

**Create:**
- `lib/src/theme/app_theme_id.dart` — `AppThemeId` enum (Flutter 의존 없는 순수 Dart)
- `lib/src/theme/app_theme.dart` — `buildAppTheme()`, 서체 조합
- `lib/src/theme/theme_providers.dart` — `activeThemeDataProvider`
- 각각의 테스트 파일

**Modify:**
- `pubspec.yaml` — `google_fonts` 의존성 추가
- `lib/src/profile/user_profile.dart` — `themeId`/`isDarkMode` 필드
- `lib/src/profile/profile_repository.dart` — 기본값 기록, `updateTheme` 추가
- `lib/src/profile/profile_screen.dart` — 테마 선택 UI
- `lib/src/app.dart` — `activeThemeDataProvider`를 `MaterialApp.theme`에 연결
- 각 파일에 대응하는 `test/...` 파일들

---

### Task 1: AppThemeId + buildAppTheme

**Files:**
- Create: `lib/src/theme/app_theme_id.dart`
- Create: `lib/src/theme/app_theme.dart`
- Test: `test/src/theme/app_theme_test.dart`
- Modify: `pubspec.yaml`

**Interfaces:**
- Consumes: 없음
- Produces: `enum AppThemeId { neonParty, minimalClean }`, `ThemeData buildAppTheme({required AppThemeId themeId, required bool isDark})` — Task 2(프로필 모델), Task 3(provider)에서 사용

- [ ] **Step 1: pubspec.yaml에 google_fonts 추가**

`pubspec.yaml`의 `dependencies:` 블록에서 다음 줄을:

```yaml
  flutter_riverpod: ^3.3.2
```

다음으로 교체:

```yaml
  flutter_riverpod: ^3.3.2
  google_fonts: ^6.2.1
```

그리고 실행:

```bash
flutter pub get
```

- [ ] **Step 2: 실패하는 테스트 작성**

`test/src/theme/app_theme_test.dart` 전체를 다음으로 작성:

```dart
import 'package:drinking_game/src/theme/app_theme.dart';
import 'package:drinking_game/src/theme/app_theme_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('neonParty dark uses the dark background and neon accents', () {
    final theme = buildAppTheme(themeId: AppThemeId.neonParty, isDark: true);

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF131018));
    expect(theme.colorScheme.secondary, const Color(0xFF3EE6E0));
    expect(theme.colorScheme.tertiary, const Color(0xFF8B3EFF));
  });

  test('neonParty light uses the light background with the same accents', () {
    final theme = buildAppTheme(themeId: AppThemeId.neonParty, isDark: false);

    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF5F0FA));
    expect(theme.colorScheme.secondary, const Color(0xFF3EE6E0));
    expect(theme.colorScheme.tertiary, const Color(0xFF8B3EFF));
  });

  test('minimalClean dark uses the dark surface with the coral/navy accents', () {
    final theme = buildAppTheme(themeId: AppThemeId.minimalClean, isDark: true);

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF242220));
    expect(theme.colorScheme.secondary, const Color(0xFF8A8580));
    expect(theme.colorScheme.tertiary, const Color(0xFF2E3192));
  });

  test('minimalClean light uses the warm off-white background', () {
    final theme = buildAppTheme(themeId: AppThemeId.minimalClean, isDark: false);

    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, const Color(0xFFFAF7F2));
  });

  test('headline uses a different font family from body text (Gaegu vs Noto Sans KR)', () {
    final theme = buildAppTheme(themeId: AppThemeId.neonParty, isDark: true);

    expect(theme.textTheme.headlineSmall?.fontFamily, isNotNull);
    expect(theme.textTheme.bodyLarge?.fontFamily, isNotNull);
    expect(
      theme.textTheme.headlineSmall?.fontFamily,
      isNot(equals(theme.textTheme.bodyLarge?.fontFamily)),
    );
  });
}
```

- [ ] **Step 3: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/theme/app_theme_test.dart
```

Expected: FAIL (`lib/src/theme/app_theme.dart`, `lib/src/theme/app_theme_id.dart` 파일이 없어서 컴파일 에러)

- [ ] **Step 4: AppThemeId 작성**

`lib/src/theme/app_theme_id.dart` 전체를 다음으로 작성:

```dart
enum AppThemeId { neonParty, minimalClean }
```

- [ ] **Step 5: buildAppTheme 작성**

`lib/src/theme/app_theme.dart` 전체를 다음으로 작성:

```dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_theme_id.dart';

ThemeData buildAppTheme({required AppThemeId themeId, required bool isDark}) {
  final brightness = isDark ? Brightness.dark : Brightness.light;
  switch (themeId) {
    case AppThemeId.neonParty:
      return ThemeData(
        useMaterial3: true,
        brightness: brightness,
        scaffoldBackgroundColor: isDark ? const Color(0xFF131018) : const Color(0xFFF5F0FA),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF3EA5),
          brightness: brightness,
        ).copyWith(
          secondary: const Color(0xFF3EE6E0),
          tertiary: const Color(0xFF8B3EFF),
        ),
        textTheme: _buildTextTheme(isDark ? Colors.white : const Color(0xFF2B1E38)),
      );
    case AppThemeId.minimalClean:
      return ThemeData(
        useMaterial3: true,
        brightness: brightness,
        scaffoldBackgroundColor: isDark ? const Color(0xFF242220) : const Color(0xFFFAF7F2),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE8603C),
          brightness: brightness,
        ).copyWith(
          secondary: const Color(0xFF8A8580),
          tertiary: const Color(0xFF2E3192),
        ),
        textTheme: _buildTextTheme(isDark ? const Color(0xFFF2ECE4) : const Color(0xFF2B2B2B)),
      );
  }
}

TextTheme _buildTextTheme(Color textColor) {
  final base = GoogleFonts.notoSansKrTextTheme().apply(
    bodyColor: textColor,
    displayColor: textColor,
  );
  return base.copyWith(
    displayLarge: GoogleFonts.gaegu(textStyle: base.displayLarge, fontWeight: FontWeight.bold),
    displayMedium: GoogleFonts.gaegu(textStyle: base.displayMedium, fontWeight: FontWeight.bold),
    displaySmall: GoogleFonts.gaegu(textStyle: base.displaySmall, fontWeight: FontWeight.bold),
    headlineLarge: GoogleFonts.gaegu(textStyle: base.headlineLarge, fontWeight: FontWeight.bold),
    headlineMedium: GoogleFonts.gaegu(textStyle: base.headlineMedium, fontWeight: FontWeight.bold),
    headlineSmall: GoogleFonts.gaegu(textStyle: base.headlineSmall, fontWeight: FontWeight.bold),
    titleLarge: GoogleFonts.gaegu(textStyle: base.titleLarge, fontWeight: FontWeight.bold),
  );
}
```

- [ ] **Step 6: 테스트 통과 확인**

```bash
flutter test test/src/theme/app_theme_test.dart
```

Expected: PASS (5개 테스트 모두 통과)

- [ ] **Step 7: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 8: 커밋**

```bash
git add pubspec.yaml pubspec.lock lib/src/theme/app_theme_id.dart lib/src/theme/app_theme.dart test/src/theme/app_theme_test.dart
git commit -m "feat: add AppThemeId and buildAppTheme with Gaegu/Noto Sans KR typography"
```

---

### Task 2: UserProfile/ProfileRepository — 테마 필드 저장

**Files:**
- Modify: `lib/src/profile/user_profile.dart`
- Modify: `lib/src/profile/profile_repository.dart`
- Modify: `test/src/profile/user_profile_test.dart`
- Modify: `test/src/profile/profile_repository_test.dart`

**Interfaces:**
- Consumes: `AppThemeId`(Task 1)
- Produces: `UserProfile.themeId`/`isDarkMode`, `ProfileRepository.updateTheme({required uid, required AppThemeId themeId, required bool isDarkMode})` — Task 3, 4에서 사용

- [ ] **Step 1: 실패하는 테스트 추가**

`test/src/profile/user_profile_test.dart`의 `main()` 안, 마지막 테스트가 끝나는 `}` 바로 다음(파일 끝, `main()`을 닫는 `}` 이전)에 추가:

```dart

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
```

`test/src/profile/user_profile_test.dart` 상단 import에 추가:

```dart
import 'package:drinking_game/src/theme/app_theme_id.dart';
```

`test/src/profile/profile_repository_test.dart`의 `group('ProfileRepository', ...)` 안, 마지막 테스트(`'updateNickname changes only the nickname field'`)가 끝나는 `}` 바로 다음(그 `group`을 닫는 `}` 이전)에 추가:

```dart

    test('createProfileIfNotExists defaults themeId to neonParty and isDarkMode to true', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = ProfileRepository(firestore: firestore);

      await repository.createProfileIfNotExists(
        uid: 'uid-1',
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
```

`test/src/profile/profile_repository_test.dart` 상단 import에 추가:

```dart
import 'package:drinking_game/src/theme/app_theme_id.dart';
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/profile/user_profile_test.dart test/src/profile/profile_repository_test.dart
```

Expected: FAIL (`themeId`/`isDarkMode` 필드가 아직 없고, `updateTheme`이 아직 없어서 실패)

- [ ] **Step 3: UserProfile 수정**

`lib/src/profile/user_profile.dart` 전체를 다음으로 교체:

```dart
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
```

- [ ] **Step 4: ProfileRepository 수정**

`lib/src/profile/profile_repository.dart` 전체를 다음으로 교체:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

import '../theme/app_theme_id.dart';
import 'user_profile.dart';

class ProfileRepository {
  ProfileRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users => _firestore.collection('users');

  Future<void> createProfileIfNotExists({
    required String uid,
    required String googleDisplayName,
    String? photoUrl,
  }) async {
    final doc = _users.doc(uid);
    final snapshot = await doc.get();
    if (snapshot.exists) return;

    await doc.set({
      'nickname': googleDisplayName,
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
```

- [ ] **Step 5: 테스트 통과 확인**

```bash
flutter test test/src/profile/user_profile_test.dart test/src/profile/profile_repository_test.dart
```

Expected: PASS (기존 테스트 포함 전체 통과)

- [ ] **Step 6: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 7: 커밋**

```bash
git add lib/src/profile/user_profile.dart lib/src/profile/profile_repository.dart test/src/profile/user_profile_test.dart test/src/profile/profile_repository_test.dart
git commit -m "feat: persist theme selection on the user profile"
```

---

### Task 3: activeThemeDataProvider

**Files:**
- Create: `lib/src/theme/theme_providers.dart`
- Test: `test/src/theme/theme_providers_test.dart`

**Interfaces:**
- Consumes: `buildAppTheme`(Task 1), `currentUserProfileProvider`(기존, `lib/src/profile/profile_providers.dart`)
- Produces: `activeThemeDataProvider: Provider<ThemeData>` — Task 5(`app.dart`)에서 사용

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/theme/theme_providers_test.dart` 전체를 다음으로 작성:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/theme/theme_providers.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('defaults to neonParty dark when there is no signed-in profile', () {
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(MockFirebaseAuth()),
        firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
      ],
    );
    addTearDown(container.dispose);

    final theme = container.read(activeThemeDataProvider);

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF131018));
  });

  test('uses the signed-in user\'s saved theme once the profile loads', () async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': '테스터',
      'googleDisplayName': '테스터',
      'photoUrl': null,
      'createdAt': Timestamp.now(),
      'themeId': 'minimalClean',
      'isDarkMode': false,
    });
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(
          MockFirebaseAuth(mockUser: MockUser(uid: 'uid-1'), signedIn: true),
        ),
        firestoreProvider.overrideWithValue(firestore),
      ],
    );
    addTearDown(container.dispose);

    await container.read(currentUserProfileProvider.future);

    final theme = container.read(activeThemeDataProvider);

    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, const Color(0xFFFAF7F2));
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/theme/theme_providers_test.dart
```

Expected: FAIL (`lib/src/theme/theme_providers.dart` 파일이 없어서 컴파일 에러)

- [ ] **Step 3: activeThemeDataProvider 작성**

`lib/src/theme/theme_providers.dart` 전체를 다음으로 작성:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'app_theme.dart';
import 'app_theme_id.dart';

final activeThemeDataProvider = Provider<ThemeData>((ref) {
  final profile = ref.watch(currentUserProfileProvider).value;
  if (profile == null) {
    return buildAppTheme(themeId: AppThemeId.neonParty, isDark: true);
  }
  return buildAppTheme(themeId: profile.themeId, isDark: profile.isDarkMode);
});
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/theme/theme_providers_test.dart
```

Expected: PASS (2개 테스트 모두 통과)

- [ ] **Step 5: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 6: 커밋**

```bash
git add lib/src/theme/theme_providers.dart test/src/theme/theme_providers_test.dart
git commit -m "feat: add activeThemeDataProvider computing the current user's theme"
```

---

### Task 4: ProfileScreen — 테마 선택 UI

**Files:**
- Modify: `lib/src/profile/profile_screen.dart`
- Modify: `test/src/profile/profile_screen_test.dart`

**Interfaces:**
- Consumes: `AppThemeId`(Task 1), `ProfileRepository.updateTheme`(Task 2)
- Produces: 없음 (사용자가 실제로 테마를 바꿀 수 있는 통합 지점)

- [ ] **Step 1: 실패하는 테스트 추가**

`test/src/profile/profile_screen_test.dart`의 `main()` 안, 마지막 테스트가 끝나는 `}` 바로 다음(파일 끝, `main()`을 닫는 `}` 이전)에 추가:

```dart

  testWidgets('shows theme chips and highlights the current selection', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
      'themeId': 'minimalClean',
      'isDarkMode': false,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final minimalChip = tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '미니멀 클린'));
    expect(minimalChip.selected, isTrue);
    final neonChip = tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '네온 파티'));
    expect(neonChip.selected, isFalse);
  });

  testWidgets('tapping a theme chip updates the saved theme', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
      'themeId': 'neonParty',
      'isDarkMode': true,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, '미니멀 클린'));
    await tester.pumpAndSettle();

    final snapshot = await firestore.collection('users').doc('uid-1').get();
    expect(snapshot.get('themeId'), 'minimalClean');
  });

  testWidgets('toggling the dark mode switch updates the saved preference', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
      'themeId': 'neonParty',
      'isDarkMode': true,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    final snapshot = await firestore.collection('users').doc('uid-1').get();
    expect(snapshot.get('isDarkMode'), isFalse);
  });
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/profile/profile_screen_test.dart
```

Expected: FAIL (테마 선택 UI가 아직 없음)

- [ ] **Step 3: ProfileScreen 수정**

`lib/src/profile/profile_screen.dart` 전체를 다음으로 교체:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../theme/app_theme_id.dart';
import 'profile_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _editNickname(
    BuildContext context,
    WidgetRef ref,
    String uid,
    String currentNickname,
  ) async {
    final controller = TextEditingController(text: currentNickname);
    final newNickname = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('닉네임 변경'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('저장'),
          ),
        ],
      ),
    );

    if (newNickname != null && newNickname.isNotEmpty && newNickname != currentNickname) {
      await ref.read(profileRepositoryProvider).updateNickname(uid: uid, nickname: newNickname);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentUserProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('프로필')),
      body: profileAsync.when(
        data: (profile) {
          if (profile == null) {
            return const Center(child: Text('프로필을 찾을 수 없습니다.'));
          }
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('닉네임: ${profile.nickname}'),
                TextButton(
                  onPressed: () => _editNickname(context, ref, profile.uid, profile.nickname),
                  child: const Text('닉네임 변경'),
                ),
                const SizedBox(height: 16),
                const Text('테마'),
                const SizedBox(height: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ChoiceChip(
                      label: const Text('네온 파티'),
                      selected: profile.themeId == AppThemeId.neonParty,
                      onSelected: (_) => ref.read(profileRepositoryProvider).updateTheme(
                            uid: profile.uid,
                            themeId: AppThemeId.neonParty,
                            isDarkMode: profile.isDarkMode,
                          ),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('미니멀 클린'),
                      selected: profile.themeId == AppThemeId.minimalClean,
                      onSelected: (_) => ref.read(profileRepositoryProvider).updateTheme(
                            uid: profile.uid,
                            themeId: AppThemeId.minimalClean,
                            isDarkMode: profile.isDarkMode,
                          ),
                    ),
                  ],
                ),
                SwitchListTile(
                  title: const Text('다크 모드'),
                  value: profile.isDarkMode,
                  onChanged: (value) => ref.read(profileRepositoryProvider).updateTheme(
                        uid: profile.uid,
                        themeId: profile.themeId,
                        isDarkMode: value,
                      ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    await ref.read(authRepositoryProvider).signOut();
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                  child: const Text('로그아웃'),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('오류: $error')),
      ),
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/profile/profile_screen_test.dart
```

Expected: PASS (기존 3개 + 새 3개, 총 6개 테스트 통과)

- [ ] **Step 5: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 6: 커밋**

```bash
git add lib/src/profile/profile_screen.dart test/src/profile/profile_screen_test.dart
git commit -m "feat: add theme picker and dark-mode switch to ProfileScreen"
```

---

### Task 5: DrinkingGameApp — 테마 연결

**Files:**
- Modify: `lib/src/app.dart`
- Test: `test/src/app_test.dart`

**Interfaces:**
- Consumes: `activeThemeDataProvider`(Task 3)
- Produces: 없음 (이 계획의 최종 통합 지점 — 실제로 앱 전체에 테마가 적용됨)

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/app_test.dart` 전체를 다음으로 작성:

```dart
import 'package:drinking_game/src/app.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/theme/theme_providers.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('wires activeThemeDataProvider into the MaterialApp theme', (tester) async {
    final customTheme = ThemeData(scaffoldBackgroundColor: const Color(0xFF123456));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeThemeDataProvider.overrideWithValue(customTheme),
          firebaseAuthProvider.overrideWithValue(MockFirebaseAuth()),
          firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
        ],
        child: const DrinkingGameApp(),
      ),
    );
    await tester.pump();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme?.scaffoldBackgroundColor, const Color(0xFF123456));
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/app_test.dart
```

Expected: FAIL (`DrinkingGameApp`이 아직 `ConsumerWidget`이 아니고 `theme`을 연결하지 않아서 실패 — `activeThemeDataProvider.overrideWithValue`를 쓰려면 `DrinkingGameApp`이 이 provider를 실제로 watch해야 함)

- [ ] **Step 3: DrinkingGameApp 수정**

`lib/src/app.dart` 전체를 다음으로 교체:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'theme/theme_providers.dart';
import 'widgets/auth_gate.dart';

class DrinkingGameApp extends ConsumerWidget {
  const DrinkingGameApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(activeThemeDataProvider);
    return MaterialApp(
      title: '술게임',
      theme: theme,
      home: const AuthGate(),
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/app_test.dart
```

Expected: PASS

- [ ] **Step 5: 전체 테스트 스위트 실행 및 정적 분석**

```bash
flutter test
flutter analyze
```

Expected: 모든 테스트 PASS, 새로운 경고 없음

- [ ] **Step 6: 커밋**

```bash
git add lib/src/app.dart test/src/app_test.dart
git commit -m "feat: apply activeThemeDataProvider to the MaterialApp"
```

---

### Task 6: 수동 검증 (실제 브라우저)

> ⚠️ 이 작업은 사람이 직접 수행해야 합니다. 자동화 테스트는 네트워크가 필요한 실제 폰트 렌더링을 검증하지 않으므로, 이 단계에서 눈으로 직접 확인이 꼭 필요합니다.

**Files:** 없음 (검증 전용)

- [ ] **Step 1: 전체 테스트 & 정적 분석**

```bash
flutter test
flutter analyze
```

- [ ] **Step 2: 웹으로 실행**

```bash
flutter run -d chrome
```

- [ ] **Step 3: 폰트 렌더링 확인**

로그인 후 프로필 화면에서 제목/버튼이 손글씨풍(Gaegu)으로, 본문은 노토산스로 실제 렌더링되는지 확인(인터넷 연결 필요 — google_fonts가 런타임에 폰트를 내려받음).

- [ ] **Step 4: 테마 전환 확인**

프로필 화면에서 "네온 파티"/"미니멀 클린" 칩을 눌러 전환 → 앱 전체(대기실, 카드뽑기, 룰렛 화면 포함)의 배경/포인트 컬러가 즉시 바뀌는지 확인. 다크 모드 스위치를 눌러 4가지 조합(네온-다크/네온-라이트/미니멀-다크/미니멀-라이트)이 전부 잘 나오는지 확인.

- [ ] **Step 5: 계정 저장 확인**

테마를 바꾼 뒤 로그아웃 → 다시 로그인(같은 계정) → 바꾼 테마가 그대로 유지되는지 확인. 가능하면 다른 브라우저/시크릿 창으로 같은 계정 로그인해서도 동일한 테마가 적용되는지 확인.

---

## 다음 계획 (범위 밖)

- 브랜딩(앱 이름 "오늘 술래"/태그라인 "부어라 마셔라" 반영)
- 게임 요소 비주얼(카드/룰렛에 이모지·캐릭터 반영)
- 카드 공개 애니메이션
- 가독성(글씨/버튼 크기) 개선
- 반응형 웹 레이아웃
