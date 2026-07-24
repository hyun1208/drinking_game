# 방(Room) 시스템 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 이름과 선택적 비밀번호를 가진 방을 숫자 코드로 만들고 참가하며, 방장이 참가자 강퇴 / 게임 시작·종료 / 게임 선택권 위임을 실시간으로 제어할 수 있는 방 시스템을 구현한다. Firestore TTL로 방치된 방을 자동 정리한다.

**Architecture:** Cloud Firestore의 `rooms/{code}` 문서와 그 하위 `participants` 서브컬렉션으로 방 상태를 표현한다. `RoomRepository`가 Firestore 접근(방 생성/참가/강퇴/상태 변경/위임)을 캡슐화하고, Riverpod `StreamProvider.family`가 room/participants 실시간 스트림을 UI에 연결한다. `RoomLobbyScreen`이 `waiting`/`playing` 상태에 따라 다른 화면을 보여주며, 내가 강퇴되거나 방이 닫히면 실시간 리스너로 감지해 자동으로 홈으로 돌아간다.

**Tech Stack:** Flutter, cloud_firestore, flutter_riverpod (Plan 1과 동일 스택, 신규 패키지 추가 없음). 테스트는 기존과 동일하게 firebase_auth_mocks, fake_cloud_firestore 사용.

## Global Constraints

- Firebase 요금제는 무료 플랜(Spark)만 사용 — Cloud Functions 없이 구현한다.
- 방 코드는 스펙상 4~6자리가 허용되나, 이 계획에서는 6자리 숫자로 고정한다(충돌 확률을 낮추고 구현을 단순화하기 위함).
- **방 이름 & 비밀번호**: 방 생성 시 방 이름(`roomName`, 필수)과 비밀번호(`password`, 선택)를 입력받는다. 비밀번호는 Cloud Functions 없이 클라이언트에서 직접 비교해야 하므로 Firestore에 평문으로 저장한다 — 캐주얼 파티 게임이라 민감한 인증 수단이 아니며, 이 트레이드오프는 사용자 승인됨. `Room` 모델은 평문 비밀번호를 절대 노출하지 않고 `hasPassword`(bool)만 제공한다 — 비밀번호 원문은 `RoomRepository` 내부에서만 다룬다.
- **"게임 시작/종료" 해석**: `waiting → playing` 전환은 "게임 시작" 버튼. `playing` 상태에서 방장이 누르는 "게임 종료"는 `playing → waiting`으로 되돌려 대기실(로비)로 복귀시킨다(라운드/게임 세션 종료). 이것과 별개로, 대기실(`waiting`)에서 방장이 누르는 "방 닫기"는 `status → ended`로 전환하며, 이때 모든 클라이언트가 실시간 리스너로 감지해 홈 화면으로 돌아간다. `ended` 상태의 방은 재입장이 불가능하며(참가는 `waiting` 상태에서만 허용) 별도 삭제 로직 없이 Firestore TTL이 정리한다.
- 참가자 본인이 "나가기"를 누르는 것도 강퇴와 동일한 원리(자기 참가자 문서 삭제)로 구현한다(스펙에 명시되어 있지 않지만 방 참가 흐름을 완결짓기 위해 포함).
- `selectedGameType`은 방 생성 시 `'cardDraw'`로 고정한다 — 현재 스펙 범위에 미니게임이 카드뽑기 하나뿐이므로 게임 종류 선택 UI는 만들지 않는다(추후 미니게임이 늘어나면 별도 계획에서 선택 UI 추가).
- `roundSettings`(`totalRounds`, `pickTimeLimitSec`)는 방 생성 시 기본값(`1`, `20`)으로 기록만 해두고, 이를 바꾸는 설정 화면은 이번 범위 밖이다(Plan 3에서 카드뽑기 게임과 함께 구현).
- 방/참가자 관련 주요 이벤트(생성/참가/강퇴/나가기/상태 변경/위임)마다 `lastActivityAt`, `expiresAt`(now + 1시간)을 갱신한다.
- Firestore `rooms` 컬렉션의 `expiresAt` 필드에 대한 TTL 정책은 Firebase 콘솔에서 수동으로 설정해야 한다(SDK로 불가능) — Task 10에서 사람이 수행.
- `rooms`/`rooms/{code}/participants` 컬렉션에 대한 Firestore 보안 규칙이 현재 저장소에 전혀 없다(기존 `firestore.rules`에는 `users/{userId}`만 있음) — Task 3에서 추가하고, Task 10에서 사람이 배포한다. 규칙은 "로그인한 사용자는 누구나 읽고 쓸 수 있음(단, 방 생성 시 `hostUid`는 자신이어야 함)" 수준으로 단순하게 유지한다 — 방장 전용 작업(강퇴/상태 변경/위임)을 규칙 단으로 세밀하게 강제하는 것은 Cloud Functions 없이는 과도하게 복잡해지므로 범위 밖이며, 클라이언트 UI가 이미 이를 방장에게만 노출한다.
- TOCTOU(확인 후 쓰기) 경쟁 상태: `createRoom`의 코드 중복 확인과 `joinRoom`의 상태 확인은 Firestore 트랜잭션이 아닌 일반 읽기+배치 쓰기로 구현한다. 친구끼리 쓰는 소규모 캐주얼 앱이라 동시성 위험이 실질적으로 매우 낮다고 보고 의도적으로 단순하게 유지한다(사용자 확인됨).
- 결과 히스토리(`rooms/{code}/game/current/history/...`)는 이번 계획 범위 밖이다(Plan 3에서 카드뽑기 게임과 함께 구현).
- 상태관리는 Riverpod, 파일은 `lib/src/room/`에 모듈화한다.

## File Structure

**Create:**
- `lib/src/room/room.dart` — `Room` 모델, `RoomStatus` enum
- `lib/src/room/participant.dart` — `Participant` 모델
- `lib/src/room/room_repository.dart` — `RoomRepository`, `RoomNotFoundException`, `RoomNotJoinableException`, `RoomPasswordIncorrectException`
- `lib/src/room/room_providers.dart` — Riverpod 프로바이더
- `lib/src/room/room_lobby_screen.dart` — 방 대기실/게임 진행 화면 (호스트 컨트롤 포함)
- `lib/src/room/create_room_screen.dart` — 방 이름/비밀번호 입력 후 방 생성 화면
- `lib/src/room/join_room_screen.dart` — 코드/비밀번호 입력 참가 화면
- `test/src/room/room_test.dart`
- `test/src/room/participant_test.dart`
- `test/src/room/room_repository_test.dart`
- `test/src/room/room_providers_test.dart`
- `test/src/room/room_lobby_screen_test.dart`
- `test/src/room/create_room_screen_test.dart`
- `test/src/room/join_room_screen_test.dart`
- `test/src/home/home_screen_test.dart`

**Modify:**
- `firestore.rules` — `rooms`/`participants` 규칙 추가
- `lib/src/home/home_screen.dart` — "방 만들기"/"참가하기" 버튼 추가

---

### Task 1: Room & Participant 모델

**Files:**
- Create: `lib/src/room/room.dart`
- Create: `lib/src/room/participant.dart`
- Test: `test/src/room/room_test.dart`
- Test: `test/src/room/participant_test.dart`

**Interfaces:**
- Consumes: `cloud_firestore`의 `Timestamp`
- Produces: `enum RoomStatus { waiting, playing, ended }`, `class Room` (`code, hostUid, roomName, status, selectedGameType, gameSelectorUid, createdAt, lastActivityAt, totalRounds, pickTimeLimitSec, hasPassword`, `Room.fromMap(String code, Map<String, dynamic> map)`, `bool isHost(String uid)`), `class Participant` (`uid, nickname, joinedAt`, `Participant.fromMap(String uid, Map<String, dynamic> map)`) — Task 2~9에서 사용

- [ ] **Step 1: Room 실패하는 테스트 작성**

`test/src/room/room_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/room/room.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Room', () {
    test('fromMap parses a Firestore document map into a Room', () {
      final createdAt = DateTime(2026, 1, 1, 12);
      final lastActivityAt = DateTime(2026, 1, 1, 12, 30);
      final map = {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(createdAt),
        'lastActivityAt': Timestamp.fromDate(lastActivityAt),
        'expiresAt': Timestamp.fromDate(lastActivityAt),
        'roundSettings': {'totalRounds': 3, 'pickTimeLimitSec': 20},
        'password': null,
      };

      final room = Room.fromMap('123456', map);

      expect(room.code, '123456');
      expect(room.hostUid, 'uid-host');
      expect(room.roomName, '금요일 파티');
      expect(room.status, RoomStatus.waiting);
      expect(room.selectedGameType, 'cardDraw');
      expect(room.gameSelectorUid, 'uid-host');
      expect(room.createdAt, createdAt);
      expect(room.lastActivityAt, lastActivityAt);
      expect(room.totalRounds, 3);
      expect(room.pickTimeLimitSec, 20);
      expect(room.hasPassword, isFalse);
    });

    test('hasPassword is true when a non-empty password is stored', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': '1234',
      });

      expect(room.hasPassword, isTrue);
    });

    test('isHost returns true only for the hostUid', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'playing',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': null,
      });

      expect(room.isHost('uid-host'), isTrue);
      expect(room.isHost('uid-other'), isFalse);
    });

    test('status parses playing and ended values', () {
      expect(RoomStatus.values.byName('playing'), RoomStatus.playing);
      expect(RoomStatus.values.byName('ended'), RoomStatus.ended);
    });
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/room_test.dart
```

Expected: FAIL (`room.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: Room 최소 구현 작성**

`lib/src/room/room.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

enum RoomStatus { waiting, playing, ended }

class Room {
  const Room({
    required this.code,
    required this.hostUid,
    required this.roomName,
    required this.status,
    required this.selectedGameType,
    required this.gameSelectorUid,
    required this.createdAt,
    required this.lastActivityAt,
    required this.totalRounds,
    required this.pickTimeLimitSec,
    required this.hasPassword,
  });

  final String code;
  final String hostUid;
  final String roomName;
  final RoomStatus status;
  final String selectedGameType;
  final String gameSelectorUid;
  final DateTime createdAt;
  final DateTime lastActivityAt;
  final int totalRounds;
  final int pickTimeLimitSec;
  final bool hasPassword;

  bool isHost(String uid) => hostUid == uid;

  factory Room.fromMap(String code, Map<String, dynamic> map) {
    final roundSettings = map['roundSettings'] as Map<String, dynamic>;
    final password = map['password'] as String?;
    return Room(
      code: code,
      hostUid: map['hostUid'] as String,
      roomName: map['roomName'] as String,
      status: RoomStatus.values.byName(map['status'] as String),
      selectedGameType: map['selectedGameType'] as String,
      gameSelectorUid: map['gameSelectorUid'] as String,
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      lastActivityAt: (map['lastActivityAt'] as Timestamp).toDate(),
      totalRounds: roundSettings['totalRounds'] as int,
      pickTimeLimitSec: roundSettings['pickTimeLimitSec'] as int,
      hasPassword: password != null && password.isNotEmpty,
    );
  }
}
```

- [ ] **Step 4: Room 테스트 통과 확인**

```bash
flutter test test/src/room/room_test.dart
```

Expected: PASS (4개 테스트 모두 통과)

- [ ] **Step 5: Participant 실패하는 테스트 작성**

`test/src/room/participant_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/room/participant.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap parses a Firestore document map into a Participant', () {
    final joinedAt = DateTime(2026, 1, 1, 12);
    final map = {
      'nickname': '홍길동',
      'joinedAt': Timestamp.fromDate(joinedAt),
    };

    final participant = Participant.fromMap('uid-1', map);

    expect(participant.uid, 'uid-1');
    expect(participant.nickname, '홍길동');
    expect(participant.joinedAt, joinedAt);
  });
}
```

- [ ] **Step 6: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/participant_test.dart
```

Expected: FAIL (`participant.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 7: Participant 최소 구현 작성**

`lib/src/room/participant.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

class Participant {
  const Participant({
    required this.uid,
    required this.nickname,
    required this.joinedAt,
  });

  final String uid;
  final String nickname;
  final DateTime joinedAt;

  factory Participant.fromMap(String uid, Map<String, dynamic> map) {
    return Participant(
      uid: uid,
      nickname: map['nickname'] as String,
      joinedAt: (map['joinedAt'] as Timestamp).toDate(),
    );
  }
}
```

- [ ] **Step 8: Participant 테스트 통과 확인**

```bash
flutter test test/src/room/participant_test.dart
```

Expected: PASS

- [ ] **Step 9: 커밋**

```bash
git add lib/src/room/room.dart lib/src/room/participant.dart test/src/room/room_test.dart test/src/room/participant_test.dart
git commit -m "feat: add Room and Participant models"
```

> **참고 (이미 구현된 저장소에서 이 태스크를 다시 수행하는 경우):** `lib/src/room/room.dart`와 `test/src/room/room_test.dart`가 이미 존재한다면(이전 버전의 Task 1 결과), 위 코드로 덮어써서 `roomName`/`hasPassword` 필드를 추가하고, 동일한 TDD 사이클(실패 확인 → 구현 → 통과 확인)로 검증한 뒤 커밋한다.

---

### Task 2: RoomRepository — 방 생성 & 참가

**Files:**
- Create: `lib/src/room/room_repository.dart`
- Test: `test/src/room/room_repository_test.dart`

**Interfaces:**
- Consumes: `FirebaseFirestore`, `Room`/`RoomStatus` (Task 1)
- Produces: `class RoomNotFoundException`, `class RoomNotJoinableException`, `class RoomPasswordIncorrectException`, `class RoomRepository` — `RoomRepository({required FirebaseFirestore firestore})`, `Future<String> createRoom({required String hostUid, required String hostNickname, required String roomName, String? password})`, `Future<void> joinRoom({required String code, required String uid, required String nickname, String? password})`, `Stream<Room?> watchRoom(String code)` (Task 3~9에서 사용)

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/room/room_repository_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/room/room.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RoomRepository createRoom/joinRoom', () {
    test('createRoom creates a room document and adds the host as a participant', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);

      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );

      expect(code.length, 6);
      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.exists, isTrue);
      expect(roomSnapshot.get('hostUid'), 'uid-host');
      expect(roomSnapshot.get('roomName'), '금요일 파티');
      expect(roomSnapshot.get('status'), 'waiting');
      expect(roomSnapshot.get('gameSelectorUid'), 'uid-host');
      expect(roomSnapshot.get('selectedGameType'), 'cardDraw');
      expect(roomSnapshot.get('password'), isNull);
      final expiresAt = (roomSnapshot.get('expiresAt') as Timestamp).toDate();
      expect(expiresAt.isAfter(DateTime.now().add(const Duration(minutes: 55))), isTrue);
      expect(expiresAt.isBefore(DateTime.now().add(const Duration(hours: 1, minutes: 5))), isTrue);

      final hostParticipant = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-host')
          .get();
      expect(hostParticipant.exists, isTrue);
      expect(hostParticipant.get('nickname'), '방장');
    });

    test('createRoom stores the given password', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);

      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
        password: '1234',
      );

      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('password'), '1234');
    });

    test('createRoom generates a distinct code for each room', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);

      final code1 = await repository.createRoom(
        hostUid: 'uid-host-1',
        hostNickname: '방장1',
        roomName: '방1',
      );
      final code2 = await repository.createRoom(
        hostUid: 'uid-host-2',
        hostNickname: '방장2',
        roomName: '방2',
      );

      expect(code1, isNot(code2));
    });

    test('joinRoom adds a participant to a waiting room without a password', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );

      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      final participant = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest')
          .get();
      expect(participant.exists, isTrue);
      expect(participant.get('nickname'), '참가자');
      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('lastActivityAt'), isNotNull);
    });

    test('joinRoom succeeds with the correct password', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
        password: '1234',
      );

      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자', password: '1234');

      final participant = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest')
          .get();
      expect(participant.exists, isTrue);
    });

    test('joinRoom throws RoomPasswordIncorrectException for a wrong or missing password', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
        password: '1234',
      );

      expect(
        repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자', password: '0000'),
        throwsA(isA<RoomPasswordIncorrectException>()),
      );
      expect(
        repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자'),
        throwsA(isA<RoomPasswordIncorrectException>()),
      );
    });

    test('joinRoom throws RoomNotFoundException for an unknown code', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);

      expect(
        repository.joinRoom(code: '000000', uid: 'uid-guest', nickname: '참가자'),
        throwsA(isA<RoomNotFoundException>()),
      );
    });

    test('joinRoom throws RoomNotJoinableException when the room is not waiting', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await firestore.collection('rooms').doc(code).update({'status': 'playing'});

      expect(
        repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자'),
        throwsA(isA<RoomNotJoinableException>()),
      );
    });

    test('watchRoom emits null for a non-existent room and the room after creation', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);

      final missing = await repository.watchRoom('000000').first;
      expect(missing, isNull);

      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final room = await repository.watchRoom(code).first;
      expect(room?.hostUid, 'uid-host');
      expect(room?.roomName, '금요일 파티');
      expect(room?.status, RoomStatus.waiting);
    });
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/room_repository_test.dart
```

Expected: FAIL (`room_repository.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: 최소 구현 작성**

`lib/src/room/room_repository.dart`:

```dart
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'participant.dart';
import 'room.dart';

class RoomNotFoundException implements Exception {
  RoomNotFoundException(this.code);

  final String code;

  @override
  String toString() => '방을 찾을 수 없습니다: $code';
}

class RoomNotJoinableException implements Exception {
  RoomNotJoinableException(this.code);

  final String code;

  @override
  String toString() => '참가할 수 없는 방입니다: $code';
}

class RoomPasswordIncorrectException implements Exception {
  RoomPasswordIncorrectException(this.code);

  final String code;

  @override
  String toString() => '비밀번호가 올바르지 않습니다: $code';
}

class RoomRepository {
  RoomRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;
  final Random _random = Random();

  CollectionReference<Map<String, dynamic>> get _rooms => _firestore.collection('rooms');

  String _generateCode() => (_random.nextInt(900000) + 100000).toString();

  Future<String> _generateUniqueCode() async {
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = _generateCode();
      final snapshot = await _rooms.doc(code).get();
      if (!snapshot.exists) return code;
    }
    throw StateError('방 코드 생성에 실패했습니다. 다시 시도해주세요.');
  }

  Future<String> createRoom({
    required String hostUid,
    required String hostNickname,
    required String roomName,
    String? password,
  }) async {
    final code = await _generateUniqueCode();
    final roomRef = _rooms.doc(code);
    final batch = _firestore.batch();
    batch.set(roomRef, {
      'hostUid': hostUid,
      'code': code,
      'roomName': roomName,
      'status': RoomStatus.waiting.name,
      'selectedGameType': 'cardDraw',
      'gameSelectorUid': hostUid,
      'createdAt': FieldValue.serverTimestamp(),
      'lastActivityAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(hours: 1))),
      'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
      'password': password,
    });
    batch.set(roomRef.collection('participants').doc(hostUid), {
      'nickname': hostNickname,
      'joinedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return code;
  }

  Future<void> joinRoom({
    required String code,
    required String uid,
    required String nickname,
    String? password,
  }) async {
    final roomRef = _rooms.doc(code);
    final snapshot = await roomRef.get();
    if (!snapshot.exists) {
      throw RoomNotFoundException(code);
    }
    if (snapshot.get('status') != RoomStatus.waiting.name) {
      throw RoomNotJoinableException(code);
    }
    final storedPassword = snapshot.get('password') as String?;
    if (storedPassword != null && storedPassword.isNotEmpty && storedPassword != password) {
      throw RoomPasswordIncorrectException(code);
    }

    final batch = _firestore.batch();
    batch.set(roomRef.collection('participants').doc(uid), {
      'nickname': nickname,
      'joinedAt': FieldValue.serverTimestamp(),
    });
    _touchActivity(batch, roomRef);
    await batch.commit();
  }

  void _touchActivity(WriteBatch batch, DocumentReference<Map<String, dynamic>> roomRef) {
    batch.update(roomRef, {
      'lastActivityAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(hours: 1))),
    });
  }

  Stream<Room?> watchRoom(String code) {
    return _rooms.doc(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return Room.fromMap(code, snapshot.data()!);
    });
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/room/room_repository_test.dart
```

Expected: PASS (9개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/room/room_repository.dart test/src/room/room_repository_test.dart
git commit -m "feat: add RoomRepository create/join with room name and password"
```

> **참고 (이미 구현된 저장소에서 이 태스크를 다시 수행하는 경우):** `lib/src/room/room_repository.dart`가 이미 존재한다면(이전 버전의 Task 2 결과, `roomName`/`password` 파라미터가 없는 버전), 위 코드로 덮어써서 시그니처를 변경하고 `RoomPasswordIncorrectException`을 추가한다. `Participant` import는 이 태스크에서 실제로 쓰이지 않으므로 추가하지 않는다(Task 4에서 `watchParticipants`를 추가할 때 함께 넣는다).

---

### Task 3: Firestore 보안 규칙 추가 (rooms/participants)

**Files:**
- Modify: `firestore.rules`

**Interfaces:**
- Consumes: 없음 (Firestore 선언적 설정 파일)
- Produces: `rooms/{code}`와 그 하위 `participants/{uid}`에 대한 읽기/쓰기 규칙 — Task 10에서 사람이 배포하여 실제 Firestore에서 방 시스템이 동작하도록 함

이 태스크는 Dart 코드가 아니므로 `flutter test`로 검증하지 않는다. 규칙 문법이 올바른지는 자체 검토로 확인한다.

- [ ] **Step 1: 현재 파일 확인**

`firestore.rules`의 현재 내용:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
  }
}
```

- [ ] **Step 2: `rooms`/`participants` 규칙 추가**

`firestore.rules` 전체를 다음으로 교체:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }

    match /rooms/{code} {
      allow read: if request.auth != null;
      allow create: if request.auth != null
        && request.resource.data.hostUid == request.auth.uid;
      allow update: if request.auth != null;
      allow delete: if false;

      match /participants/{uid} {
        allow read: if request.auth != null;
        allow write: if request.auth != null;
      }
    }
  }
}
```

- [ ] **Step 3: 자체 검토**

다음을 확인한다:
- `users/{userId}` 규칙은 그대로 유지되었는가 (수정/삭제되지 않았는가)
- `rooms/{code}` 문서 생성 시 `hostUid`가 요청자 자신의 uid와 일치해야만 허용되는가 (다른 사람인 척 방을 만들 수 없도록)
- 방 삭제(`allow delete: if false`)는 클라이언트에서 불가능하고 Firestore TTL로만 정리되는가 (계획의 TTL 제약과 일치)
- `participants` 서브컬렉션 규칙이 상위 `rooms/{code}` match 블록 안에 중첩되어 있는가 (문법 오류 없이 중괄호가 정확히 닫혀 있는가)

- [ ] **Step 4: 커밋**

```bash
git add firestore.rules
git commit -m "chore: add Firestore security rules for rooms and participants"
```

---

### Task 4: RoomRepository — 방장 권한 (강퇴/시작/종료/위임)

**Files:**
- Modify: `lib/src/room/room_repository.dart` (Task 2의 `RoomRepository` 클래스에 메서드 추가)
- Modify: `test/src/room/room_repository_test.dart` (새 `group` 추가)

**Interfaces:**
- Consumes: `RoomRepository`, `RoomNotFoundException` (Task 2), `Participant` (Task 1)
- Produces: `Stream<List<Participant>> watchParticipants(String code)`, `Stream<bool> watchIsParticipant(String code, String uid)`, `Future<void> removeParticipant({required String code, required String uid})`, `Future<void> updateStatus({required String code, required RoomStatus status})`, `Future<void> delegateGameSelector({required String code, required String gameSelectorUid})` (Task 5~9에서 사용)

- [ ] **Step 1: 실패하는 테스트 추가**

`test/src/room/room_repository_test.dart`의 `main()` 안, 기존 `group`이 끝나는 `}` 바로 다음에 추가:

```dart

  group('RoomRepository host actions', () {
    test('watchParticipants emits participants ordered by join time', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      final participants = await repository.watchParticipants(code).first;

      expect(participants.map((p) => p.uid), ['uid-host', 'uid-guest']);
    });

    test('removeParticipant deletes the participant document', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      await repository.removeParticipant(code: code, uid: 'uid-guest');

      final snapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest')
          .get();
      expect(snapshot.exists, isFalse);
    });

    test('watchIsParticipant reflects participant presence in real time', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      expect(await repository.watchIsParticipant(code, 'uid-guest').first, isTrue);

      await repository.removeParticipant(code: code, uid: 'uid-guest');

      expect(await repository.watchIsParticipant(code, 'uid-guest').first, isFalse);
    });

    test('updateStatus changes the room status', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );

      await repository.updateStatus(code: code, status: RoomStatus.playing);

      final room = await repository.watchRoom(code).first;
      expect(room?.status, RoomStatus.playing);
    });

    test('delegateGameSelector changes gameSelectorUid', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      await repository.delegateGameSelector(code: code, gameSelectorUid: 'uid-guest');

      final room = await repository.watchRoom(code).first;
      expect(room?.gameSelectorUid, 'uid-guest');
    });
  });
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/room_repository_test.dart
```

Expected: FAIL (`watchParticipants` 등이 아직 없어서 컴파일 에러)

- [ ] **Step 3: 최소 구현 추가**

`lib/src/room/room_repository.dart`의 `import 'room.dart';` 바로 다음 줄에 `Participant`를 사용하는 import가 없다면 추가하고(이미 `import 'participant.dart';`가 있다면 그대로 둔다), `watchRoom` 메서드 바로 다음(클래스 닫는 `}` 이전)에 추가:

```dart

  Stream<List<Participant>> watchParticipants(String code) {
    return _rooms.doc(code).collection('participants').orderBy('joinedAt').snapshots().map(
          (snapshot) => snapshot.docs.map((doc) => Participant.fromMap(doc.id, doc.data())).toList(),
        );
  }

  Stream<bool> watchIsParticipant(String code, String uid) {
    return _rooms.doc(code).collection('participants').doc(uid).snapshots().map(
          (snapshot) => snapshot.exists,
        );
  }

  Future<void> removeParticipant({required String code, required String uid}) async {
    final roomRef = _rooms.doc(code);
    final batch = _firestore.batch();
    batch.delete(roomRef.collection('participants').doc(uid));
    _touchActivity(batch, roomRef);
    await batch.commit();
  }

  Future<void> updateStatus({required String code, required RoomStatus status}) async {
    final roomRef = _rooms.doc(code);
    final batch = _firestore.batch();
    batch.update(roomRef, {'status': status.name});
    _touchActivity(batch, roomRef);
    await batch.commit();
  }

  Future<void> delegateGameSelector({required String code, required String gameSelectorUid}) async {
    final roomRef = _rooms.doc(code);
    final batch = _firestore.batch();
    batch.update(roomRef, {'gameSelectorUid': gameSelectorUid});
    _touchActivity(batch, roomRef);
    await batch.commit();
  }
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/room/room_repository_test.dart
```

Expected: PASS (14개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/room/room_repository.dart test/src/room/room_repository_test.dart
git commit -m "feat: add RoomRepository host actions (kick, status, delegate)"
```

---

### Task 5: Room Riverpod 프로바이더

**Files:**
- Create: `lib/src/room/room_providers.dart`
- Test: `test/src/room/room_providers_test.dart`

**Interfaces:**
- Consumes: `firestoreProvider` (`lib/src/profile/profile_providers.dart`), `RoomRepository`/`Room`/`Participant` (Task 1~4)
- Produces: `roomRepositoryProvider` (`Provider<RoomRepository>`), `roomProvider` (`StreamProvider.family<Room?, String>`), `roomParticipantsProvider` (`StreamProvider.family<List<Participant>, String>`), `isRoomParticipantProvider` (`StreamProvider.family<bool, (String code, String uid)>`) — Task 6~9에서 사용

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/room/room_providers_test.dart`:

```dart
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room.dart';
import 'package:drinking_game/src/room/room_providers.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('roomProvider emits the created room', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);

    final code = await container.read(roomRepositoryProvider).createRoom(
          hostUid: 'uid-host',
          hostNickname: '방장',
          roomName: '금요일 파티',
        );

    final subscription = container.listen(roomProvider(code), (_, __) {});
    addTearDown(subscription.close);

    final room = await container.read(roomProvider(code).future);

    expect(room?.status, RoomStatus.waiting);
    expect(room?.roomName, '금요일 파티');
  });

  test('roomParticipantsProvider emits participants for the room', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);
    final repository = container.read(roomRepositoryProvider);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    final subscription = container.listen(roomParticipantsProvider(code), (_, __) {});
    addTearDown(subscription.close);

    final participants = await container.read(roomParticipantsProvider(code).future);

    expect(participants.single.uid, 'uid-host');
  });

  test('isRoomParticipantProvider reflects membership for a (code, uid) pair', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);
    final repository = container.read(roomRepositoryProvider);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    final subscription = container.listen(isRoomParticipantProvider((code, 'uid-host')), (_, __) {});
    addTearDown(subscription.close);

    final isParticipant = await container.read(isRoomParticipantProvider((code, 'uid-host')).future);

    expect(isParticipant, isTrue);
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/room_providers_test.dart
```

Expected: FAIL (`room_providers.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: 최소 구현 작성**

`lib/src/room/room_providers.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'participant.dart';
import 'room.dart';
import 'room_repository.dart';

final roomRepositoryProvider = Provider<RoomRepository>((ref) {
  return RoomRepository(firestore: ref.watch(firestoreProvider));
});

final roomProvider = StreamProvider.family<Room?, String>((ref, code) {
  return ref.watch(roomRepositoryProvider).watchRoom(code);
});

final roomParticipantsProvider = StreamProvider.family<List<Participant>, String>((ref, code) {
  return ref.watch(roomRepositoryProvider).watchParticipants(code);
});

final isRoomParticipantProvider = StreamProvider.family<bool, (String code, String uid)>((ref, member) {
  return ref.watch(roomRepositoryProvider).watchIsParticipant(member.$1, member.$2);
});
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/room/room_providers_test.dart
```

Expected: PASS (3개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/room/room_providers.dart test/src/room/room_providers_test.dart
git commit -m "feat: add Riverpod providers for room state"
```

---

### Task 6: RoomLobbyScreen (대기실 + 게임 진행 placeholder)

**Files:**
- Create: `lib/src/room/room_lobby_screen.dart`
- Test: `test/src/room/room_lobby_screen_test.dart`

**Interfaces:**
- Consumes: `roomProvider`, `roomParticipantsProvider`, `isRoomParticipantProvider`, `roomRepositoryProvider` (Task 5), `authStateChangesProvider` (`lib/src/auth/auth_providers.dart`), `Room`/`RoomStatus` (Task 1)
- Produces: `class RoomLobbyScreen extends ConsumerWidget` (`RoomLobbyScreen({required String code})`) — Task 7, 8, 9에서 사용

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/room/room_lobby_screen_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_lobby_screen.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpLobby(
    WidgetTester tester, {
    required FirebaseFirestore firestore,
    required MockFirebaseAuth firebaseAuth,
    required String code,
  }) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          home: const Scaffold(body: Text('홈')),
        ),
      ),
    );
    navigatorKey.currentState!.push(
      MaterialPageRoute(builder: (_) => RoomLobbyScreen(code: code)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('host sees the room name, participant list and a start-game button', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.text('금요일 파티'), findsOneWidget);
    expect(find.text('방장 · 게임 선택자'), findsOneWidget);
    expect(find.text('게임 시작'), findsOneWidget);
  });

  testWidgets('kicking a participant removes them from the list', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.text('참가자'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_remove));
    await tester.pumpAndSettle();

    expect(find.text('참가자'), findsNothing);
  });

  testWidgets('delegating game selection moves the 게임 선택자 badge', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    await tester.tap(find.byIcon(Icons.swap_horiz));
    await tester.pumpAndSettle();

    expect(find.textContaining('게임 선택자'), findsOneWidget);
    final snapshot = await firestore.collection('rooms').doc(code).get();
    expect(snapshot.get('gameSelectorUid'), 'uid-guest');
  });

  testWidgets('non-host who gets kicked is popped back to the previous screen', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.byType(RoomLobbyScreen), findsOneWidget);

    await repository.removeParticipant(code: code, uid: 'uid-guest');
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsNothing);
    expect(find.text('홈'), findsOneWidget);
  });

  testWidgets('ending the room (방 닫기) pops everyone back', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    await tester.tap(find.text('방 닫기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsNothing);
    expect(find.text('홈'), findsOneWidget);
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/room_lobby_screen_test.dart
```

Expected: FAIL (`room_lobby_screen.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: 최소 구현 작성**

`lib/src/room/room_lobby_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import 'room.dart';
import 'room_providers.dart';

class RoomLobbyScreen extends ConsumerWidget {
  const RoomLobbyScreen({required this.code, super.key});

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final roomAsync = ref.watch(roomProvider(code));

    ref.listen(isRoomParticipantProvider((code, myUid)), (previous, next) {
      if (previous?.value == true && next.value == false) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });

    ref.listen(roomProvider(code), (previous, next) {
      if (next.value?.status == RoomStatus.ended) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });

    return Scaffold(
      appBar: AppBar(title: Text(roomAsync.value?.roomName ?? '방 코드: $code')),
      body: roomAsync.when(
        data: (room) {
          if (room == null) {
            return const Center(child: Text('방이 종료되었습니다.'));
          }
          if (room.status == RoomStatus.playing) {
            return _PlayingPlaceholder(code: code, isHost: room.isHost(myUid));
          }
          return _WaitingLobby(code: code, room: room, myUid: myUid);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('오류: $error')),
      ),
    );
  }
}

class _WaitingLobby extends ConsumerWidget {
  const _WaitingLobby({required this.code, required this.room, required this.myUid});

  final String code;
  final Room room;
  final String myUid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final participantsAsync = ref.watch(roomParticipantsProvider(code));
    final isHost = room.isHost(myUid);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('참가 코드: $code'),
        ),
        Expanded(
          child: participantsAsync.when(
            data: (participants) => ListView(
              children: [
                for (final participant in participants)
                  ListTile(
                    title: Text(participant.nickname),
                    subtitle: Text(
                      [
                        if (participant.uid == room.hostUid) '방장',
                        if (participant.uid == room.gameSelectorUid) '게임 선택자',
                      ].join(' · '),
                    ),
                    trailing: isHost && participant.uid != myUid
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (participant.uid != room.gameSelectorUid)
                                IconButton(
                                  icon: const Icon(Icons.swap_horiz),
                                  tooltip: '게임 선택권 위임',
                                  onPressed: () => ref
                                      .read(roomRepositoryProvider)
                                      .delegateGameSelector(
                                        code: code,
                                        gameSelectorUid: participant.uid,
                                      ),
                                ),
                              IconButton(
                                icon: const Icon(Icons.person_remove),
                                tooltip: '강퇴',
                                onPressed: () => ref
                                    .read(roomRepositoryProvider)
                                    .removeParticipant(code: code, uid: participant.uid),
                              ),
                            ],
                          )
                        : null,
                  ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => Center(child: Text('오류: $error')),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              OutlinedButton(
                onPressed: () async {
                  if (isHost) {
                    await ref
                        .read(roomRepositoryProvider)
                        .updateStatus(code: code, status: RoomStatus.ended);
                  } else {
                    await ref
                        .read(roomRepositoryProvider)
                        .removeParticipant(code: code, uid: myUid);
                  }
                  if (context.mounted) {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  }
                },
                child: Text(isHost ? '방 닫기' : '나가기'),
              ),
              if (isHost)
                ElevatedButton(
                  onPressed: () => ref
                      .read(roomRepositoryProvider)
                      .updateStatus(code: code, status: RoomStatus.playing),
                  child: const Text('게임 시작'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlayingPlaceholder extends ConsumerWidget {
  const _PlayingPlaceholder({required this.code, required this.isHost});

  final String code;
  final bool isHost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('게임이 진행 중입니다 (다음 계획에서 구현 예정)'),
          if (isHost) ...[
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => ref
                  .read(roomRepositoryProvider)
                  .updateStatus(code: code, status: RoomStatus.waiting),
              child: const Text('게임 종료'),
            ),
          ],
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/room/room_lobby_screen_test.dart
```

Expected: PASS (5개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/room/room_lobby_screen.dart test/src/room/room_lobby_screen_test.dart
git commit -m "feat: add RoomLobbyScreen with host controls"
```

---

### Task 7: CreateRoomScreen (방 이름/비밀번호 입력 후 생성)

**Files:**
- Create: `lib/src/room/create_room_screen.dart`
- Test: `test/src/room/create_room_screen_test.dart`

**Interfaces:**
- Consumes: `roomRepositoryProvider` (Task 5), `RoomLobbyScreen` (Task 6), `authStateChangesProvider`, `currentUserProfileProvider`
- Produces: `class CreateRoomScreen extends ConsumerStatefulWidget` — Task 9에서 사용

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/room/create_room_screen_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/create_room_screen.dart';
import 'package:drinking_game/src/room/room_lobby_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpCreateScreen(
    WidgetTester tester, {
    required FirebaseFirestore firestore,
    required MockFirebaseAuth firebaseAuth,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: CreateRoomScreen()),
      ),
    );
  }

  Future<void> createHostProfile(FirebaseFirestore firestore) {
    return firestore.collection('users').doc('uid-host').set({
      'nickname': 'Host',
      'googleDisplayName': 'Host',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  testWidgets('creating a room with a name navigates to the lobby', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createHostProfile(firestore);

    await pumpCreateScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '방 이름'), '금요일 파티');
    await tester.tap(find.text('만들기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsOneWidget);
  });

  testWidgets('shows an error when the room name is empty', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createHostProfile(firestore);

    await pumpCreateScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.tap(find.text('만들기'));
    await tester.pumpAndSettle();

    expect(find.text('방 이름을 입력해주세요.'), findsOneWidget);
    expect(find.byType(RoomLobbyScreen), findsNothing);
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/create_room_screen_test.dart
```

Expected: FAIL (`create_room_screen.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: 최소 구현 작성**

`lib/src/room/create_room_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../profile/profile_providers.dart';
import 'room_lobby_screen.dart';
import 'room_providers.dart';

class CreateRoomScreen extends ConsumerStatefulWidget {
  const CreateRoomScreen({super.key});

  @override
  ConsumerState<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends ConsumerState<CreateRoomScreen> {
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isCreating = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final roomName = _nameController.text.trim();
    if (roomName.isEmpty) {
      setState(() => _errorMessage = '방 이름을 입력해주세요.');
      return;
    }
    final uid = ref.read(authStateChangesProvider).value?.uid;
    final nickname = ref.read(currentUserProfileProvider).value?.nickname;
    if (uid == null || nickname == null) return;

    final password = _passwordController.text.trim();

    setState(() {
      _isCreating = true;
      _errorMessage = null;
    });
    final code = await ref.read(roomRepositoryProvider).createRoom(
          hostUid: uid,
          hostNickname: nickname,
          roomName: roomName,
          password: password.isEmpty ? null : password,
        );
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => RoomLobbyScreen(code: code)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch (rather than only read-on-demand) so these StreamProviders are
    // subscribed as soon as this screen is built. Without this, the first
    // `ref.read` inside `_create()` would race the underlying auth/profile
    // streams: on the very first subscription the value is still
    // `AsyncLoading` (null) until a microtask/frame lets it resolve, causing
    // the create action to bail out with no uid/nickname available.
    ref.watch(authStateChangesProvider);
    ref.watch(currentUserProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('방 만들기')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: '방 이름'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: '비밀번호 (선택)'),
              ),
              const SizedBox(height: 16),
              if (_isCreating)
                const CircularProgressIndicator()
              else
                ElevatedButton(
                  onPressed: _create,
                  child: const Text('만들기'),
                ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/room/create_room_screen_test.dart
```

Expected: PASS (2개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/room/create_room_screen.dart test/src/room/create_room_screen_test.dart
git commit -m "feat: add CreateRoomScreen with room name and password"
```

---

### Task 8: JoinRoomScreen (코드/비밀번호 입력 참가)

**Files:**
- Create: `lib/src/room/join_room_screen.dart`
- Test: `test/src/room/join_room_screen_test.dart`

**Interfaces:**
- Consumes: `roomRepositoryProvider`, `RoomNotFoundException`, `RoomNotJoinableException`, `RoomPasswordIncorrectException` (Task 2~5), `RoomLobbyScreen` (Task 6), `authStateChangesProvider`, `currentUserProfileProvider`
- Produces: `class JoinRoomScreen extends ConsumerStatefulWidget` — Task 9에서 사용

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/room/join_room_screen_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/join_room_screen.dart';
import 'package:drinking_game/src/room/room_lobby_screen.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpJoinScreen(
    WidgetTester tester, {
    required FirebaseFirestore firestore,
    required MockFirebaseAuth firebaseAuth,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: JoinRoomScreen()),
      ),
    );
  }

  Future<void> createGuestProfile(FirebaseFirestore firestore) {
    return firestore.collection('users').doc('uid-guest').set({
      'nickname': 'Guest',
      'googleDisplayName': 'Guest',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  testWidgets('joining a valid code navigates to the room lobby', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createGuestProfile(firestore);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpJoinScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '방 코드'), code);
    await tester.tap(find.text('참가하기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsOneWidget);
  });

  testWidgets('joining a password-protected room with the correct password succeeds', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createGuestProfile(firestore);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
      password: '1234',
    );

    await pumpJoinScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '방 코드'), code);
    await tester.enterText(find.widgetWithText(TextField, '비밀번호 (해당하는 경우)'), '1234');
    await tester.tap(find.text('참가하기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomLobbyScreen), findsOneWidget);
  });

  testWidgets('shows an error for a wrong password', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createGuestProfile(firestore);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
      password: '1234',
    );

    await pumpJoinScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '방 코드'), code);
    await tester.enterText(find.widgetWithText(TextField, '비밀번호 (해당하는 경우)'), '0000');
    await tester.tap(find.text('참가하기'));
    await tester.pumpAndSettle();

    expect(find.textContaining('비밀번호가 올바르지 않습니다'), findsOneWidget);
    expect(find.byType(RoomLobbyScreen), findsNothing);
  });

  testWidgets('shows an error for an unknown code', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createGuestProfile(firestore);

    await pumpJoinScreen(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '방 코드'), '999999');
    await tester.tap(find.text('참가하기'));
    await tester.pumpAndSettle();

    expect(find.textContaining('찾을 수 없습니다'), findsOneWidget);
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/join_room_screen_test.dart
```

Expected: FAIL (`join_room_screen.dart`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: 최소 구현 작성**

`lib/src/room/join_room_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../profile/profile_providers.dart';
import 'room_lobby_screen.dart';
import 'room_providers.dart';
import 'room_repository.dart';

class JoinRoomScreen extends ConsumerStatefulWidget {
  const JoinRoomScreen({super.key});

  @override
  ConsumerState<JoinRoomScreen> createState() => _JoinRoomScreenState();
}

class _JoinRoomScreenState extends ConsumerState<JoinRoomScreen> {
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isJoining = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _codeController.text.trim();
    final password = _passwordController.text.trim();
    final uid = ref.read(authStateChangesProvider).value?.uid;
    final nickname = ref.read(currentUserProfileProvider).value?.nickname;
    if (uid == null || nickname == null) return;

    setState(() {
      _isJoining = true;
      _errorMessage = null;
    });
    try {
      await ref.read(roomRepositoryProvider).joinRoom(
            code: code,
            uid: uid,
            nickname: nickname,
            password: password.isEmpty ? null : password,
          );
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => RoomLobbyScreen(code: code)),
        );
      }
    } on RoomNotFoundException catch (e) {
      setState(() => _errorMessage = e.toString());
    } on RoomNotJoinableException catch (e) {
      setState(() => _errorMessage = e.toString());
    } on RoomPasswordIncorrectException catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) {
        setState(() => _isJoining = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch (rather than only read-on-demand) so these StreamProviders are
    // subscribed as soon as this screen is built. Without this, the first
    // `ref.read` inside `_join()` would race the underlying auth/profile
    // streams: on the very first subscription the value is still
    // `AsyncLoading` (null) until a microtask/frame lets it resolve, causing
    // the join action to bail out with no uid/nickname available.
    ref.watch(authStateChangesProvider);
    ref.watch(currentUserProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('방 참가')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _codeController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '방 코드'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: '비밀번호 (해당하는 경우)'),
              ),
              const SizedBox(height: 16),
              if (_isJoining)
                const CircularProgressIndicator()
              else
                ElevatedButton(
                  onPressed: _join,
                  child: const Text('참가하기'),
                ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/room/join_room_screen_test.dart
```

Expected: PASS (4개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/room/join_room_screen.dart test/src/room/join_room_screen_test.dart
git commit -m "feat: add JoinRoomScreen with password support"
```

---

### Task 9: HomeScreen 연결 (방 만들기 / 참가하기)

**Files:**
- Modify: `lib/src/home/home_screen.dart` (전체 교체)
- Test: `test/src/home/home_screen_test.dart`

**Interfaces:**
- Consumes: `CreateRoomScreen` (Task 7), `JoinRoomScreen` (Task 8)
- Produces: 홈 화면에서 방 생성/참가 진입점 제공 (이후 계획 없음, 이 계획의 최종 통합 지점)

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/home/home_screen_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/home/home_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/create_room_screen.dart';
import 'package:drinking_game/src/room/join_room_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpHome(
    WidgetTester tester, {
    required FirebaseFirestore firestore,
    required MockFirebaseAuth firebaseAuth,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
  }

  Future<void> createHostProfile(FirebaseFirestore firestore) {
    return firestore.collection('users').doc('uid-host').set({
      'nickname': 'Host',
      'googleDisplayName': 'Host',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  testWidgets('tapping 방 만들기 opens the create room screen', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createHostProfile(firestore);

    await pumpHome(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.tap(find.text('방 만들기'));
    await tester.pumpAndSettle();

    expect(find.byType(CreateRoomScreen), findsOneWidget);
  });

  testWidgets('tapping 참가하기 opens the join room screen', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    await createHostProfile(firestore);

    await pumpHome(tester, firestore: firestore, firebaseAuth: firebaseAuth);
    await tester.pumpAndSettle();

    await tester.tap(find.text('참가하기'));
    await tester.pumpAndSettle();

    expect(find.byType(JoinRoomScreen), findsOneWidget);
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/home/home_screen_test.dart
```

Expected: FAIL (버튼이 아직 없어서 텍스트를 찾지 못함)

- [ ] **Step 3: HomeScreen 수정**

`lib/src/home/home_screen.dart` 전체를 다음으로 교체:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import '../profile/profile_screen.dart';
import '../room/create_room_screen.dart';
import '../room/join_room_screen.dart';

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
            icon: const Icon(Icons.account_circle_rounded, size: 28),
            tooltip: '프로필',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('환영합니다, $nickname님'),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CreateRoomScreen()),
                );
              },
              child: const Text('방 만들기'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const JoinRoomScreen()),
                );
              },
              child: const Text('참가하기'),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/home/home_screen_test.dart
```

Expected: PASS (2개 테스트 모두 통과)

- [ ] **Step 5: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: Plan 1 + Plan 2의 모든 테스트가 PASS

- [ ] **Step 6: 커밋**

```bash
git add lib/src/home/home_screen.dart test/src/home/home_screen_test.dart
git commit -m "feat: wire room creation and joining into HomeScreen"
```

---

### Task 10: 수동 검증 (Firestore 보안 규칙 배포 + TTL 설정 + 실제 멀티탭 테스트)

> ⚠️ 이 작업은 사람이 직접 수행해야 합니다. Firebase 콘솔/CLI 설정과 여러 브라우저 탭/계정으로의 실시간 동작 확인이 필요합니다.

**Files:** 없음 (검증 전용)

- [x] **Step 1: 정적 분석 & 전체 테스트**

```bash
flutter analyze
flutter test
```

Expected: 에러 없음, 모든 테스트 PASS

- [x] **Step 2: Firestore 보안 규칙 배포**

```bash
firebase deploy --only firestore:rules
```

Task 3에서 수정한 `firestore.rules`가 실제 프로젝트에 배포되었는지 Firebase 콘솔 → Firestore Database → 규칙 탭에서 확인한다.

- [x] **Step 3: Firestore TTL 정책 설정**

Firebase 콘솔(또는 Google Cloud 콘솔) → Firestore Database → TTL 탭 → `rooms` 컬렉션에 `expiresAt` 필드를 TTL 대상으로 추가한다. (TTL 삭제는 즉시 일어나지 않으므로 이번 검증에서는 정책이 등록되었는지만 확인하고, 실제 삭제까지 기다릴 필요는 없다.)

- [x] **Step 4: 웹으로 실행**

```bash
flutter run -d chrome
```

- [x] **Step 5: 방 생성/참가 흐름 확인 (이름 + 비밀번호 없음)**

호스트 계정으로 로그인 → "방 만들기" → 방 이름 입력(비밀번호는 비워둠) → "만들기" → 방 이름이 표시되는 대기실로 이동하는지 확인. 시크릿 창(또는 다른 브라우저)에서 다른 구글 계정으로 로그인 → "참가하기" → 방금 만든 코드 입력(비밀번호 빈칸) → 대기실에 참가자로 표시되는지 확인 (호스트 화면에서도 실시간으로 참가자 목록이 갱신되는지 확인).

- [ ] **Step 6: 비밀번호가 있는 방 확인**

호스트가 비밀번호를 설정해 새 방을 만든다 → 다른 계정이 코드만 입력하고 비밀번호를 틀리거나 비워두면 "비밀번호가 올바르지 않습니다" 오류가 뜨는지 확인 → 올바른 비밀번호를 입력하면 참가에 성공하는지 확인.

- [ ] **Step 7: 방장 권한 확인**

호스트 화면에서 참가자에게 "게임 선택권 위임" 아이콘 클릭 → "게임 선택자" 배지가 이동하는지 확인. "강퇴" 아이콘 클릭 → 참가자 쪽 화면이 자동으로 홈으로 돌아가는지 확인.

- [ ] **Step 8: 게임 시작/종료/방 삭제 확인**

호스트가 "게임 시작" 클릭 → 양쪽 화면 모두 "게임이 진행 중입니다" placeholder로 바뀌는지 확인. 호스트가 "게임 종료" 클릭 → 양쪽 모두 대기실로 돌아가는지 확인. 호스트가 "방 삭제" 클릭 → 확인창이 뜨고, 확인하면 모든 참가자 화면이 자동으로 홈으로 돌아가는지 확인 (`방 닫기`는 이후 즉시 삭제 방식인 "방 삭제"로 변경됨 — Firestore 문서 자체가 삭제되고 TTL 대기 없음).

- [ ] **Step 9: 재참가 불가 확인**

삭제된 방의 코드로 다시 "참가하기"를 시도 → "방을 찾을 수 없습니다" 오류가 표시되는지 확인 (문서가 즉시 삭제되므로 `RoomNotFoundException`이 뜬다 — 이전에는 "참가할 수 없는 방입니다"였으나 삭제 방식으로 바뀌며 메시지도 바뀜).

---

## 다음 계획 (범위 밖)

- Plan 3: 카드 뽑기 미니게임 실제 구현 (사전 설정 화면, 실시간 카드 선택, 타이머, 자동 배정, 결과 공개/히스토리) — `RoomLobbyScreen`의 `_PlayingPlaceholder`를 실제 게임 화면으로 교체
