# Firebase 인증 & 프로필 기반(Foundation) 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 구글 소셜 로그인으로 로그인하고, 앱 내에서 별도로 편집 가능한 닉네임 프로필을 갖는 Flutter Web 앱의 기반을 만든다.

**Architecture:** Flutter + Firebase Auth(구글 로그인) + Cloud Firestore(사용자 프로필) + Riverpod(상태관리). `lib/src/` 아래에 `auth/`, `profile/`, `home/`, `widgets/`로 기능별 폴더를 나누어 모듈화한다. 리포지토리 계층(AuthRepository, ProfileRepository)이 Firebase SDK를 감싸고, Riverpod 프로바이더가 이를 UI에 연결한다.

**Tech Stack:** Flutter, firebase_core, firebase_auth, cloud_firestore, flutter_riverpod. 테스트는 firebase_auth_mocks, fake_cloud_firestore로 실제 Firebase 없이 진행.

## Global Constraints

- Firebase 요금제는 무료 플랜(Spark)만 사용 — Cloud Functions(서버 코드)는 쓰지 않는다.
- 배포 순서는 Flutter Web이 먼저이고, Android/iOS는 이후 단계이므로 이번 계획은 웹 로그인 흐름(`signInWithPopup`)만 구현한다. 모바일 네이티브 로그인(`google_sign_in` 패키지)은 범위 밖이며 이후 별도 계획에서 추가한다.
- 앱 패키지/번들 식별자는 `com.hyundata.drinking_game` (이미 적용 완료).
- 상태관리는 Riverpod, 데이터/실시간 동기화는 Cloud Firestore를 사용한다.
- 파일은 `lib/src/<feature>/` 구조로 기능별로 모듈화한다 (auth, profile, home, widgets).
- 닉네임은 최초 로그인 시 구글 표시 이름으로 기본 설정되고, 이후 앱 내 별도 메뉴에서 언제든 변경 가능해야 한다 (중복 허용, 부적절 단어 필터링은 범위 밖).

---

### Task 1: Firebase 프로젝트 생성 & FlutterFire 연결 (수동 설정)

> ⚠️ 이 작업은 사람이 직접 수행해야 합니다. 브라우저와 구글 계정이 필요하며 에이전트가 대신할 수 없습니다.

**Files:**
- Create (도구가 자동 생성): `lib/firebase_options.dart`, `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`, `macos/Runner/GoogleService-Info.plist`, `web/index.html` 내 Firebase 웹 설정 스니펫

**Interfaces:**
- Produces: `DefaultFirebaseOptions.currentPlatform` (Task 2에서 `Firebase.initializeApp(options: ...)`에 사용)

- [ ] **Step 1: Firebase CLI 설치 및 로그인**

```bash
npm install -g firebase-tools
firebase login
```

- [ ] **Step 2: FlutterFire CLI 설치**

```bash
dart pub global activate flutterfire_cli
```

- [ ] **Step 3: Firebase 콘솔에서 새 프로젝트 생성**

https://console.firebase.google.com 에서 새 프로젝트를 만든다. 프로젝트 이름 예: `hyundata-drinking-game`.

- [ ] **Step 4: FlutterFire로 프로젝트 연결**

프로젝트 루트(`c:/fluter_data/drinking_game/drinking_game`)에서 실행:

```bash
flutterfire configure
```

- 방금 만든 Firebase 프로젝트를 선택
- 플랫폼은 `web`, `android`, `ios`를 모두 체크 (지금은 web만 쓰지만 이후 계획에서 모바일도 쓸 예정이므로 미리 등록)
- 완료되면 `lib/firebase_options.dart`가 생성됨

- [ ] **Step 5: Firebase 콘솔에서 구글 로그인 활성화**

Firebase 콘솔 → Authentication → Sign-in method → "Google" 항목을 활성화하고 프로젝트 지원 이메일을 설정한다.

- [ ] **Step 6: 승인된 도메인 확인**

Firebase 콘솔 → Authentication → Settings → Authorized domains에 `localhost`가 포함되어 있는지 확인한다 (로컬 개발용, 기본으로 포함되어 있음).

- [ ] **Step 7: 검증**

```bash
flutter pub get
```

에러 없이 완료되는지 확인한다. `lib/firebase_options.dart` 파일이 생성되어 있는지 확인한다.

- [ ] **Step 8: 커밋**

```bash
git add lib/firebase_options.dart android/app/google-services.json ios/Runner/GoogleService-Info.plist macos/Runner/GoogleService-Info.plist web/index.html
git commit -m "chore: connect Firebase project via FlutterFire"
```

---

### Task 2: Firebase 초기화 및 패키지 추가

**Files:**
- Modify: `pubspec.yaml`
- Modify: `lib/main.dart`

**Interfaces:**
- Consumes: `DefaultFirebaseOptions.currentPlatform` (Task 1에서 생성된 `lib/firebase_options.dart`)
- Produces: `Firebase.initializeApp()`이 `main()`에서 완료된 상태 (이후 모든 Task가 이를 전제로 함)

- [ ] **Step 1: 의존성 추가**

```bash
flutter pub add firebase_core cloud_firestore firebase_auth flutter_riverpod
flutter pub add --dev firebase_auth_mocks fake_cloud_firestore
```

- [ ] **Step 2: `lib/main.dart`를 Firebase 초기화 + Riverpod로 수정**

`lib/main.dart` 전체를 다음으로 교체:

```dart
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ProviderScope(child: MainApp()));
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(
        body: Center(
          child: Text('Hello World!'),
        ),
      ),
    );
  }
}
```

- [ ] **Step 3: 수동 검증**

```bash
flutter run -d chrome
```

브라우저가 열리고 콘솔에 Firebase 초기화 에러 없이 "Hello World!"가 표시되는지 확인한다. 확인 후 앱을 종료한다.

- [ ] **Step 4: 커밋**

```bash
git add pubspec.yaml pubspec.lock lib/main.dart
git commit -m "feat: initialize Firebase and Riverpod in main"
```

---

### Task 3: AuthRepository (구글 로그인 로직)

**Files:**
- Create: `lib/src/auth/auth_repository.dart`
- Test: `test/src/auth/auth_repository_test.dart`

**Interfaces:**
- Consumes: `FirebaseAuth` (firebase_auth 패키지)
- Produces: `class AuthRepository` — `AuthRepository({required FirebaseAuth firebaseAuth})`, `Stream<User?> authStateChanges()`, `User? get currentUser`, `Future<UserCredential> signInWithGoogle()`, `Future<void> signOut()` (Task 4에서 사용)

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/auth/auth_repository_test.dart`:

```dart
import 'package:drinking_game/src/auth/auth_repository.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthRepository', () {
    test('authStateChanges relays the underlying FirebaseAuth stream', () async {
      final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
      final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
      final repository = AuthRepository(firebaseAuth: mockFirebaseAuth);

      final firstEvent = await repository.authStateChanges().first;

      expect(firstEvent?.uid, 'uid-1');
    });

    test('currentUser returns the signed-in user', () {
      final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
      final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
      final repository = AuthRepository(firebaseAuth: mockFirebaseAuth);

      expect(repository.currentUser?.uid, 'uid-1');
    });

    test('signOut clears the current user', () async {
      final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
      final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
      final repository = AuthRepository(firebaseAuth: mockFirebaseAuth);

      await repository.signOut();

      expect(repository.currentUser, isNull);
    });

    test('signInWithGoogle throws UnsupportedError outside the web platform', () {
      final mockFirebaseAuth = MockFirebaseAuth();
      final repository = AuthRepository(firebaseAuth: mockFirebaseAuth);

      expect(repository.signInWithGoogle(), throwsA(isA<UnsupportedError>()));
    });
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/auth/auth_repository_test.dart
```

Expected: FAIL (`auth_repository.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: 최소 구현 작성**

`lib/src/auth/auth_repository.dart`:

```dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AuthRepository {
  AuthRepository({required FirebaseAuth firebaseAuth}) : _firebaseAuth = firebaseAuth;

  final FirebaseAuth _firebaseAuth;

  Stream<User?> authStateChanges() => _firebaseAuth.authStateChanges();

  User? get currentUser => _firebaseAuth.currentUser;

  Future<UserCredential> signInWithGoogle() {
    if (!kIsWeb) {
      throw UnsupportedError(
        '모바일 구글 로그인은 아직 지원되지 않습니다. 웹 배포 이후 추가될 예정입니다.',
      );
    }
    return _firebaseAuth.signInWithPopup(GoogleAuthProvider());
  }

  Future<void> signOut() => _firebaseAuth.signOut();
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/auth/auth_repository_test.dart
```

Expected: PASS (4개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/auth/auth_repository.dart test/src/auth/auth_repository_test.dart
git commit -m "feat: add AuthRepository wrapping Firebase Google sign-in"
```

---

### Task 4: Auth Riverpod 프로바이더

**Files:**
- Create: `lib/src/auth/auth_providers.dart`
- Test: `test/src/auth/auth_providers_test.dart`

**Interfaces:**
- Consumes: `AuthRepository` (Task 3)
- Produces: `firebaseAuthProvider` (`Provider<FirebaseAuth>`), `authRepositoryProvider` (`Provider<AuthRepository>`), `authStateChangesProvider` (`StreamProvider<User?>`) — Task 6, 7, 8, 9에서 사용

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/auth/auth_providers_test.dart`:

```dart
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/auth/auth_repository.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('authStateChangesProvider emits the current user from the repository', () async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);

    final container = ProviderContainer(
      overrides: [firebaseAuthProvider.overrideWithValue(mockFirebaseAuth)],
    );
    addTearDown(container.dispose);

    // Riverpod does not guarantee a StreamProvider stays subscribed across
    // an async gap unless something is listening to it; container.listen
    // keeps it alive so the .future read below actually resolves.
    final subscription = container.listen(authStateChangesProvider, (_, __) {});
    addTearDown(subscription.close);

    final user = await container.read(authStateChangesProvider.future);

    expect(user?.uid, 'uid-1');
  });

  test('authRepositoryProvider builds a repository backed by the overridden auth instance', () {
    final mockFirebaseAuth = MockFirebaseAuth();
    final container = ProviderContainer(
      overrides: [firebaseAuthProvider.overrideWithValue(mockFirebaseAuth)],
    );
    addTearDown(container.dispose);

    final repository = container.read(authRepositoryProvider);

    expect(repository, isA<AuthRepository>());
    expect(repository.currentUser, isNull);
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/auth/auth_providers_test.dart
```

Expected: FAIL (`auth_providers.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: 최소 구현 작성**

`lib/src/auth/auth_providers.dart`:

```dart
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
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/auth/auth_providers_test.dart
```

Expected: PASS (2개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/auth/auth_providers.dart test/src/auth/auth_providers_test.dart
git commit -m "feat: add Riverpod providers for auth state"
```

---

### Task 5: UserProfile 모델 & ProfileRepository

**Files:**
- Create: `lib/src/profile/user_profile.dart`
- Create: `lib/src/profile/profile_repository.dart`
- Test: `test/src/profile/user_profile_test.dart`
- Test: `test/src/profile/profile_repository_test.dart`

**Interfaces:**
- Consumes: `FirebaseFirestore` (cloud_firestore 패키지)
- Produces: `class UserProfile` (`uid`, `nickname`, `googleDisplayName`, `photoUrl`, `createdAt` 필드, `UserProfile.fromMap(String uid, Map<String, dynamic> map)`), `class ProfileRepository` — `ProfileRepository({required FirebaseFirestore firestore})`, `Future<void> createProfileIfNotExists({required String uid, required String googleDisplayName, String? photoUrl})`, `Stream<UserProfile?> watchProfile(String uid)`, `Future<void> updateNickname({required String uid, required String nickname})` (Task 6, 8, 9에서 사용)

- [ ] **Step 1: UserProfile 실패하는 테스트 작성**

`test/src/profile/user_profile_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/profile/user_profile.dart';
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
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/profile/user_profile_test.dart
```

Expected: FAIL (`user_profile.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: UserProfile 최소 구현 작성**

`lib/src/profile/user_profile.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.nickname,
    required this.googleDisplayName,
    required this.createdAt,
    this.photoUrl,
  });

  final String uid;
  final String nickname;
  final String googleDisplayName;
  final String? photoUrl;
  final DateTime createdAt;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> map) {
    return UserProfile(
      uid: uid,
      nickname: map['nickname'] as String,
      googleDisplayName: map['googleDisplayName'] as String,
      photoUrl: map['photoUrl'] as String?,
      createdAt: (map['createdAt'] as Timestamp).toDate(),
    );
  }
}
```

- [ ] **Step 4: UserProfile 테스트 통과 확인**

```bash
flutter test test/src/profile/user_profile_test.dart
```

Expected: PASS (2개 테스트 모두 통과)

- [ ] **Step 5: ProfileRepository 실패하는 테스트 작성**

`test/src/profile/profile_repository_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/profile/profile_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProfileRepository', () {
    test('createProfileIfNotExists creates a new profile document', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = ProfileRepository(firestore: firestore);

      await repository.createProfileIfNotExists(
        uid: 'uid-1',
        googleDisplayName: 'Gildong Hong',
        photoUrl: 'https://example.com/photo.png',
      );

      final snapshot = await firestore.collection('users').doc('uid-1').get();
      expect(snapshot.exists, isTrue);
      expect(snapshot.get('nickname'), 'Gildong Hong');
      expect(snapshot.get('googleDisplayName'), 'Gildong Hong');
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
        googleDisplayName: 'Gildong Hong',
      );

      await repository.updateNickname(uid: 'uid-1', nickname: '새닉네임');

      final snapshot = await firestore.collection('users').doc('uid-1').get();
      expect(snapshot.get('nickname'), '새닉네임');
      expect(snapshot.get('googleDisplayName'), 'Gildong Hong');
    });
  });
}
```

- [ ] **Step 6: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/profile/profile_repository_test.dart
```

Expected: FAIL (`profile_repository.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 7: ProfileRepository 최소 구현 작성**

`lib/src/profile/profile_repository.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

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
}
```

- [ ] **Step 8: 테스트 통과 확인**

```bash
flutter test test/src/profile/profile_repository_test.dart
```

Expected: PASS (5개 테스트 모두 통과)

- [ ] **Step 9: 커밋**

```bash
git add lib/src/profile/user_profile.dart lib/src/profile/profile_repository.dart test/src/profile/user_profile_test.dart test/src/profile/profile_repository_test.dart
git commit -m "feat: add UserProfile model and ProfileRepository"
```

---

### Task 6: Profile Riverpod 프로바이더

**Files:**
- Create: `lib/src/profile/profile_providers.dart`
- Test: `test/src/profile/profile_providers_test.dart`

**Interfaces:**
- Consumes: `authStateChangesProvider` (Task 4), `ProfileRepository`/`UserProfile` (Task 5)
- Produces: `firestoreProvider` (`Provider<FirebaseFirestore>`), `profileRepositoryProvider` (`Provider<ProfileRepository>`), `currentUserProfileProvider` (`StreamProvider<UserProfile?>`) — Task 8, 9에서 사용

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/profile/profile_providers_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('currentUserProfileProvider emits null when signed out', () async {
    final mockFirebaseAuth = MockFirebaseAuth();
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
        firestoreProvider.overrideWithValue(firestore),
      ],
    );
    addTearDown(container.dispose);

    // Keep the StreamProvider alive across the async gap (see note in
    // Task 4's test) so the .future read below actually resolves.
    final subscription = container.listen(currentUserProfileProvider, (_, __) {});
    addTearDown(subscription.close);

    final profile = await container.read(currentUserProfileProvider.future);

    expect(profile, isNull);
  });

  test('currentUserProfileProvider emits the profile for the signed-in user', () async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
        firestoreProvider.overrideWithValue(firestore),
      ],
    );
    addTearDown(container.dispose);

    final subscription = container.listen(currentUserProfileProvider, (_, __) {});
    addTearDown(subscription.close);

    final profile = await container.read(currentUserProfileProvider.future);

    expect(profile?.nickname, 'Tester');
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/profile/profile_providers_test.dart
```

Expected: FAIL (`profile_providers.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: 최소 구현 작성**

`lib/src/profile/profile_providers.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import 'profile_repository.dart';
import 'user_profile.dart';

final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(firestore: ref.watch(firestoreProvider));
});

final currentUserProfileProvider = StreamProvider<UserProfile?>((ref) {
  final authState = ref.watch(authStateChangesProvider);
  final uid = authState.value?.uid;
  if (uid == null) return Stream.value(null);
  return ref.watch(profileRepositoryProvider).watchProfile(uid);
});
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/profile/profile_providers_test.dart
```

Expected: PASS (2개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/profile/profile_providers.dart test/src/profile/profile_providers_test.dart
git commit -m "feat: add Riverpod providers for user profile"
```

---

### Task 7: LoginScreen 위젯

**Files:**
- Create: `lib/src/auth/login_screen.dart`
- Test: `test/src/auth/login_screen_test.dart`

**Interfaces:**
- Consumes: `authRepositoryProvider` (Task 4)
- Produces: `class LoginScreen extends ConsumerStatefulWidget` (Task 9에서 사용)

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/auth/login_screen_test.dart`:

```dart
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/auth/login_screen.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows a Google sign-in button', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [firebaseAuthProvider.overrideWithValue(MockFirebaseAuth())],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    expect(find.text('Google로 로그인'), findsOneWidget);
  });

  testWidgets('shows an error message when sign-in fails', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [firebaseAuthProvider.overrideWithValue(MockFirebaseAuth())],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    await tester.tap(find.text('Google로 로그인'));
    await tester.pumpAndSettle();

    expect(find.textContaining('로그인에 실패했습니다'), findsOneWidget);
  });
}
```

이 테스트는 `flutter test`가 VM에서 실행되어 `kIsWeb`이 항상 false이므로, `signInWithGoogle()`이 `UnsupportedError`를 던지는 실제 에러 처리 경로를 그대로 검증한다.

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/auth/login_screen_test.dart
```

Expected: FAIL (`login_screen.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: 최소 구현 작성**

`lib/src/auth/login_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_providers.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _isSigningIn = false;
  String? _errorMessage;

  Future<void> _handleSignIn() async {
    setState(() {
      _isSigningIn = true;
      _errorMessage = null;
    });
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } catch (e) {
      setState(() {
        _errorMessage = '로그인에 실패했습니다: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSigningIn = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('술게임에 오신 것을 환영합니다'),
            const SizedBox(height: 24),
            if (_isSigningIn)
              const CircularProgressIndicator()
            else
              ElevatedButton(
                onPressed: _handleSignIn,
                child: const Text('Google로 로그인'),
              ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/auth/login_screen_test.dart
```

Expected: PASS (2개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/auth/login_screen.dart test/src/auth/login_screen_test.dart
git commit -m "feat: add LoginScreen with Google sign-in button"
```

---

### Task 8: ProfileScreen 위젯 (닉네임 변경 + 로그아웃)

**Files:**
- Create: `lib/src/profile/profile_screen.dart`
- Test: `test/src/profile/profile_screen_test.dart`

**Interfaces:**
- Consumes: `currentUserProfileProvider`, `profileRepositoryProvider` (Task 6), `authRepositoryProvider` (Task 4)
- Produces: `class ProfileScreen extends ConsumerWidget` (Task 9에서 사용)

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/profile/profile_screen_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/profile/profile_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the current nickname and allows editing it', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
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

    expect(find.text('닉네임: Tester'), findsOneWidget);

    await tester.tap(find.text('닉네임 변경'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '새닉네임');
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    expect(find.text('닉네임: 새닉네임'), findsOneWidget);
  });

  testWidgets('signing out clears the current user', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('uid-1').set({
      'nickname': 'Tester',
      'googleDisplayName': 'Tester',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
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

    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();

    expect(mockFirebaseAuth.currentUser, isNull);
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/profile/profile_screen_test.dart
```

Expected: FAIL (`profile_screen.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: 최소 구현 작성**

`lib/src/profile/profile_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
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
                ElevatedButton(
                  onPressed: () => ref.read(authRepositoryProvider).signOut(),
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

Expected: PASS (2개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/profile/profile_screen.dart test/src/profile/profile_screen_test.dart
git commit -m "feat: add ProfileScreen with nickname editing and sign-out"
```

---

### Task 9: AuthGate + HomeScreen + 앱 연결

**Files:**
- Create: `lib/src/home/home_screen.dart`
- Create: `lib/src/widgets/auth_gate.dart`
- Create: `lib/src/app.dart`
- Modify: `lib/main.dart`
- Test: `test/src/widgets/auth_gate_test.dart`

**Interfaces:**
- Consumes: `authStateChangesProvider` (Task 4), `profileRepositoryProvider`/`currentUserProfileProvider` (Task 6), `LoginScreen` (Task 7), `ProfileScreen` (Task 8)
- Produces: `class HomeScreen`, `class AuthGate`, `class DrinkingGameApp` — 이후 Room 시스템 계획(Plan 2)에서 `HomeScreen`을 확장

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/widgets/auth_gate_test.dart`:

```dart
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/widgets/auth_gate.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows LoginScreen when signed out', (tester) async {
    final mockFirebaseAuth = MockFirebaseAuth();
    final firestore = FakeFirebaseFirestore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: AuthGate()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Google로 로그인'), findsOneWidget);
  });

  testWidgets('shows HomeScreen and creates a profile when signed in', (tester) async {
    final mockUser = MockUser(uid: 'uid-1', displayName: 'Tester');
    final mockFirebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(mockFirebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: AuthGate()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('환영합니다'), findsOneWidget);
    final snapshot = await firestore.collection('users').doc('uid-1').get();
    expect(snapshot.exists, isTrue);
    expect(snapshot.get('nickname'), 'Tester');
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/widgets/auth_gate_test.dart
```

Expected: FAIL (`auth_gate.dart`, `home_screen.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: HomeScreen 작성**

`lib/src/home/home_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import '../profile/profile_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentUserProfileProvider);
    final nickname = profileAsync.value?.nickname ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('술게임'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: Center(
        child: Text('환영합니다, $nickname님'),
      ),
    );
  }
}
```

- [ ] **Step 4: AuthGate 작성**

`lib/src/widgets/auth_gate.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../auth/login_screen.dart';
import '../home/home_screen.dart';
import '../profile/profile_providers.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateChangesProvider);

    return authState.when(
      data: (user) {
        if (user == null) {
          return const LoginScreen();
        }
        return _EnsureProfile(
          uid: user.uid,
          googleDisplayName: user.displayName ?? '익명',
          photoUrl: user.photoUrl,
        );
      },
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stack) => Scaffold(body: Center(child: Text('오류: $error'))),
    );
  }
}

class _EnsureProfile extends ConsumerStatefulWidget {
  const _EnsureProfile({
    required this.uid,
    required this.googleDisplayName,
    this.photoUrl,
  });

  final String uid;
  final String googleDisplayName;
  final String? photoUrl;

  @override
  ConsumerState<_EnsureProfile> createState() => _EnsureProfileState();
}

class _EnsureProfileState extends ConsumerState<_EnsureProfile> {
  @override
  void initState() {
    super.initState();
    ref.read(profileRepositoryProvider).createProfileIfNotExists(
          uid: widget.uid,
          googleDisplayName: widget.googleDisplayName,
          photoUrl: widget.photoUrl,
        );
  }

  @override
  Widget build(BuildContext context) {
    return const HomeScreen();
  }
}
```

- [ ] **Step 5: app.dart 작성**

`lib/src/app.dart`:

```dart
import 'package:flutter/material.dart';

import 'widgets/auth_gate.dart';

class DrinkingGameApp extends StatelessWidget {
  const DrinkingGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: '술게임',
      home: AuthGate(),
    );
  }
}
```

- [ ] **Step 6: main.dart를 app.dart를 사용하도록 수정**

`lib/main.dart` 전체를 다음으로 교체:

```dart
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_options.dart';
import 'src/app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ProviderScope(child: DrinkingGameApp()));
}
```

- [ ] **Step 7: 테스트 통과 확인**

```bash
flutter test test/src/widgets/auth_gate_test.dart
```

Expected: PASS (2개 테스트 모두 통과)

- [ ] **Step 8: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 지금까지 작성한 모든 테스트가 PASS

- [ ] **Step 9: 커밋**

```bash
git add lib/src/home/home_screen.dart lib/src/widgets/auth_gate.dart lib/src/app.dart lib/main.dart test/src/widgets/auth_gate_test.dart
git commit -m "feat: wire AuthGate, HomeScreen and app entry point"
```

---

### Task 10: 수동 검증 (실제 Firebase 프로젝트 + 브라우저)

> ⚠️ 이 작업은 사람이 직접 수행해야 합니다. 실제 구글 계정으로 로그인 팝업을 눈으로 확인해야 합니다.

**Files:** 없음 (검증 전용)

- [x] **Step 1: 정적 분석**

```bash
flutter analyze
```

Expected: 에러 없음

- [x] **Step 2: 전체 테스트 재확인**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [x] **Step 3: 웹으로 실행**

```bash
flutter run -d chrome
```

- [x] **Step 4: 로그인 흐름 확인**

"Google로 로그인" 버튼 클릭 → 실제 구글 계정 선택 팝업이 뜨는지 확인 → 로그인 후 홈 화면에 "환영합니다, {닉네임}님"이 표시되는지 확인

- [x] **Step 5: 닉네임 변경 확인**

프로필 화면(우측 상단 아이콘) → "닉네임 변경" → 새 닉네임 입력 후 저장 → 홈 화면으로 돌아가서 변경된 닉네임이 반영되는지 확인. Firebase 콘솔의 Firestore Database에서 `users/{uid}` 문서의 `nickname` 필드가 실제로 바뀌었는지 확인

- [x] **Step 6: 로그아웃 확인**

"로그아웃" 버튼 클릭 → 로그인 화면으로 돌아가는지 확인

- [x] **Step 7: 재로그인 시 프로필 유지 확인**

같은 구글 계정으로 다시 로그인 → 방금 변경한 닉네임이 그대로 유지되는지 확인 (기본값으로 덮어써지지 않아야 함)

---

## 다음 계획 (범위 밖)

- Plan 2: 방 생성/참여, 방장 권한(강퇴/시작/종료/위임), Firestore TTL 자동 삭제
- Plan 3: 카드 뽑기 미니게임 실제 구현 (실시간 카드 선택, 타이머, 결과 공개/히스토리)
