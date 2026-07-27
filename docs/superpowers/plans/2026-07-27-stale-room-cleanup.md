# 방 인원 0명 자동 정리 구현 계획 (Plan 7)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 방장이 앱을 무단 종료해도 방이 계속 살아있는 문제를 완화하기 위해, 클라이언트 하트비트(30초 주기로 `lastSeenAt` 갱신) + 미응답 판정(10분)으로 방을 정리한다. 방장이 미응답이면 방 전체를 삭제하고, 다른 참가자만 미응답이면 그 사람만 제거한다(게임선택자였다면 방장에게 회수).

**Architecture:** `RoomRepository`에 `touchLastSeen`(하트비트 본체)과 `pruneStaleParticipants`(정리 본체) 두 메서드를 추가한다. `RoomLobbyScreen`을 `ConsumerStatefulWidget`으로 바꿔 30초 주기 `Timer`로 이 두 메서드를 호출한다 — 이 위젯은 대기실/카드뽑기/룰렛 진행 중 내내 화면 트리에 남아있으므로(내부적으로 다른 화면을 반환할 뿐), 방에 머무는 동안 항상 하트비트가 돈다.

**Tech Stack:** Flutter, flutter_riverpod, cloud_firestore (기존과 동일, 신규 패키지 없음).

## Global Constraints

- 하트비트 주기: 30초. 미응답 판정 기준: `lastSeenAt`이 10분 이상 갱신되지 않음.
- `lastSeenAt` 필드가 아예 없는 참가자(배포 이전 생성됐거나 첫 하트비트 전)는 미응답으로 판정하지 않는다.
- `lastSeenAt`은 `Participant` 모델(`lib/src/room/participant.dart`)에 노출하지 않는다 — UI가 쓰지 않는 정보이므로 `RoomRepository` 내부에서만 raw Firestore 데이터로 다룬다.
- 방장(`hostUid`)이 미응답이거나 참가자 문서 자체가 없으면 기존 `deleteRoom`을 그대로 호출해 방 전체를 삭제한다(별도의 삭제 로직을 새로 만들지 않는다).
- 방장은 응답 중인데 다른 참가자가 미응답이면 그 참가자만 제거한다. 그 참가자가 `gameSelectorUid`였다면 `gameSelectorUid`를 `hostUid`로 되돌린다.
- 이 기능은 기존 `expiresAt`(마지막 활동 후 1시간) TTL을 대체하지 않는다 — 아무도 방을 보고 있지 않아 하트비트/정리가 전혀 안 도는 경우의 최종 안전망은 그대로 TTL이 맡는다.

## File Structure

**Modify:**
- `lib/src/room/room_repository.dart` — `createRoom`/`joinRoom`이 `lastSeenAt` 초기값 기록, `touchLastSeen`/`pruneStaleParticipants` 추가
- `lib/src/room/room_lobby_screen.dart` — `ConsumerStatefulWidget`으로 전환, 30초 하트비트 타이머 추가
- `test/src/room/room_repository_test.dart`, `test/src/room/room_lobby_screen_test.dart`

---

### Task 1: RoomRepository — 하트비트 + 미응답 정리

**Files:**
- Modify: `lib/src/room/room_repository.dart`
- Modify: `test/src/room/room_repository_test.dart`

**Interfaces:**
- Consumes: 기존 `deleteRoom`, `delegateGameSelector`
- Produces: `RoomRepository.touchLastSeen({required String code, required String uid})`, `RoomRepository.pruneStaleParticipants({required String code})` — Task 2(`RoomLobbyScreen`)에서 사용

- [ ] **Step 1: 실패하는 테스트로 기존 테스트 수정 + 새 테스트 추가**

`test/src/room/room_repository_test.dart`의 `test('createRoom creates a room document and adds the host as a participant', ...)` 안, `expect(hostParticipant.get('nickname'), '방장');` 바로 다음 줄에 추가:

```dart
      expect(hostParticipant.get('lastSeenAt'), isNotNull);
```

그리고 `main()` 안, 마지막 `group`(`'RoomRepository custom missions'`)이 끝나는 `}` 바로 다음(파일 끝, `main()`을 닫는 `}` 이전)에 추가:

```dart

  group('RoomRepository heartbeat and pruning', () {
    test('createRoom and joinRoom both set an initial lastSeenAt for participants', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');

      final hostSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-host')
          .get();
      final guestSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest')
          .get();
      expect(hostSnapshot.get('lastSeenAt'), isNotNull);
      expect(guestSnapshot.get('lastSeenAt'), isNotNull);
    });

    test('touchLastSeen updates the participant lastSeenAt timestamp', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final participantRef = firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-host');
      await participantRef.update({
        'lastSeenAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(minutes: 5))),
      });

      await repository.touchLastSeen(code: code, uid: 'uid-host');

      final snapshot = await participantRef.get();
      final lastSeenAt = (snapshot.get('lastSeenAt') as Timestamp).toDate();
      expect(DateTime.now().difference(lastSeenAt), lessThan(const Duration(minutes: 1)));
    });

    test('pruneStaleParticipants leaves a participant with no lastSeenAt untouched', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final guestRef = firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest');
      await guestRef.update({'lastSeenAt': FieldValue.delete()});

      await repository.pruneStaleParticipants(code: code);

      expect((await guestRef.get()).exists, isTrue);
    });

    test('pruneStaleParticipants removes a non-host participant stale for more than 10 minutes',
        () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final guestRef = firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest');
      await guestRef.update({
        'lastSeenAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(minutes: 11))),
      });

      await repository.pruneStaleParticipants(code: code);

      expect((await guestRef.get()).exists, isFalse);
      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.exists, isTrue);
    });

    test(
        'pruneStaleParticipants reclaims gameSelectorUid to the host when the selector goes stale',
        () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      await repository.delegateGameSelector(code: code, gameSelectorUid: 'uid-guest');
      final guestRef = firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-guest');
      await guestRef.update({
        'lastSeenAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(minutes: 11))),
      });

      await repository.pruneStaleParticipants(code: code);

      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('gameSelectorUid'), 'uid-host');
    });

    test('pruneStaleParticipants deletes the whole room when the host goes stale', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final hostRef = firestore
          .collection('rooms')
          .doc(code)
          .collection('participants')
          .doc('uid-host');
      await hostRef.update({
        'lastSeenAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(minutes: 11))),
      });

      await repository.pruneStaleParticipants(code: code);

      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.exists, isFalse);
    });
  });
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/room_repository_test.dart
```

Expected: FAIL (`lastSeenAt`이 아직 기록되지 않고, `touchLastSeen`/`pruneStaleParticipants`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: createRoom/joinRoom이 lastSeenAt을 기록하도록 수정**

`lib/src/room/room_repository.dart`의 `createRoom` 메서드 안, 다음 코드를:

```dart
    batch.set(roomRef.collection('participants').doc(hostUid), {
      'nickname': hostNickname,
      'joinedAt': FieldValue.serverTimestamp(),
    });
```

다음으로 교체:

```dart
    batch.set(roomRef.collection('participants').doc(hostUid), {
      'nickname': hostNickname,
      'joinedAt': FieldValue.serverTimestamp(),
      'lastSeenAt': FieldValue.serverTimestamp(),
    });
```

`joinRoom` 메서드 안, 다음 코드를:

```dart
    batch.set(roomRef.collection('participants').doc(uid), {
      'nickname': nickname,
      'joinedAt': FieldValue.serverTimestamp(),
    });
```

다음으로 교체:

```dart
    batch.set(roomRef.collection('participants').doc(uid), {
      'nickname': nickname,
      'joinedAt': FieldValue.serverTimestamp(),
      'lastSeenAt': FieldValue.serverTimestamp(),
    });
```

- [ ] **Step 4: touchLastSeen/pruneStaleParticipants 작성**

`lib/src/room/room_repository.dart`의 `addCustomMission` 메서드 바로 다음(클래스 닫는 `}` 이전)에 추가:

```dart

  static const _staleThreshold = Duration(minutes: 10);

  Future<void> touchLastSeen({required String code, required String uid}) async {
    await _rooms.doc(code).collection('participants').doc(uid).update({
      'lastSeenAt': FieldValue.serverTimestamp(),
    });
  }

  bool _isStale(QueryDocumentSnapshot<Map<String, dynamic>> participant) {
    final lastSeenAt = participant.data()['lastSeenAt'] as Timestamp?;
    if (lastSeenAt == null) return false;
    return DateTime.now().difference(lastSeenAt.toDate()) > _staleThreshold;
  }

  Future<void> pruneStaleParticipants({required String code}) async {
    final roomRef = _rooms.doc(code);
    final roomSnapshot = await roomRef.get();
    if (!roomSnapshot.exists) return;
    final hostUid = roomSnapshot.get('hostUid') as String;
    final gameSelectorUid = roomSnapshot.get('gameSelectorUid') as String;

    final participantsSnapshot = await roomRef.collection('participants').get();
    QueryDocumentSnapshot<Map<String, dynamic>>? hostParticipant;
    for (final doc in participantsSnapshot.docs) {
      if (doc.id == hostUid) {
        hostParticipant = doc;
        break;
      }
    }

    final hostIsStale = hostParticipant == null || _isStale(hostParticipant);
    if (hostIsStale) {
      await deleteRoom(code: code);
      return;
    }

    final staleDocs = participantsSnapshot.docs.where(_isStale).toList();
    if (staleDocs.isEmpty) return;

    final batch = _firestore.batch();
    for (final doc in staleDocs) {
      batch.delete(doc.reference);
    }
    if (staleDocs.any((doc) => doc.id == gameSelectorUid)) {
      batch.update(roomRef, {'gameSelectorUid': hostUid});
    }
    await batch.commit();
  }
```

- [ ] **Step 5: 테스트 통과 확인**

```bash
flutter test test/src/room/room_repository_test.dart
```

Expected: PASS (기존 테스트 포함 전체 통과)

- [ ] **Step 6: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 7: 커밋**

```bash
git add lib/src/room/room_repository.dart test/src/room/room_repository_test.dart
git commit -m "feat: add heartbeat/stale-participant pruning to RoomRepository"
```

---

### Task 2: RoomLobbyScreen — 30초 하트비트 타이머

**Files:**
- Modify: `lib/src/room/room_lobby_screen.dart`
- Modify: `test/src/room/room_lobby_screen_test.dart`

**Interfaces:**
- Consumes: `RoomRepository.touchLastSeen`/`pruneStaleParticipants`(Task 1)
- Produces: 없음 (이 계획의 최종 통합 지점)

- [ ] **Step 1: 실패하는 테스트 추가**

`test/src/room/room_lobby_screen_test.dart`의 `main()` 안, 마지막 테스트가 끝나는 `}` 바로 다음(파일 끝, `main()`을 닫는 `}` 이전)에 추가:

```dart

  testWidgets('heartbeat timer refreshes lastSeenAt and prunes stale participants', (tester) async {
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
    final guestRef = firestore
        .collection('rooms')
        .doc(code)
        .collection('participants')
        .doc('uid-guest');
    await guestRef.update({
      'lastSeenAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(minutes: 11))),
    });
    final hostRef = firestore
        .collection('rooms')
        .doc(code)
        .collection('participants')
        .doc('uid-host');
    await hostRef.update({
      'lastSeenAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(seconds: 25))),
    });

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();

    final hostSnapshot = await hostRef.get();
    final hostLastSeenAt = (hostSnapshot.get('lastSeenAt') as Timestamp).toDate();
    expect(DateTime.now().difference(hostLastSeenAt), lessThan(const Duration(seconds: 5)));
    expect((await guestRef.get()).exists, isFalse);
  });
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/room_lobby_screen_test.dart
```

Expected: FAIL (아직 하트비트 타이머가 없어서 `lastSeenAt`이 갱신되지 않고, `uid-guest`가 제거되지 않음)

- [ ] **Step 3: RoomLobbyScreen을 ConsumerStatefulWidget으로 전환**

`lib/src/room/room_lobby_screen.dart` 상단에 import 추가:

```dart
import 'dart:async';
```

파일 맨 위, 클래스 선언부터 `build` 메서드 끝까지(즉 `RoomLobbyScreen` 클래스 전체)를 다음으로 교체:

```dart
class RoomLobbyScreen extends ConsumerStatefulWidget {
  const RoomLobbyScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<RoomLobbyScreen> createState() => _RoomLobbyScreenState();
}

class _RoomLobbyScreenState extends ConsumerState<RoomLobbyScreen> {
  Timer? _heartbeatTimer;

  @override
  void initState() {
    super.initState();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      final myUid = ref.read(authStateChangesProvider).value?.uid;
      if (myUid == null) return;
      ref.read(roomRepositoryProvider).touchLastSeen(code: widget.code, uid: myUid);
      ref.read(roomRepositoryProvider).pruneStaleParticipants(code: widget.code);
    });
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final roomAsync = ref.watch(roomProvider(widget.code));

    ref.listen(isRoomParticipantProvider((widget.code, myUid)), (previous, next) {
      if (previous?.value == true && next.value == false) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });

    ref.listen(roomProvider(widget.code), (previous, next) {
      if (next is AsyncData<Room?> &&
          (next.value == null || next.value?.status == RoomStatus.ended)) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });

    return PopScope(
      canPop: false,
      child: roomAsync.when(
        data: (room) {
          if (room == null) {
            return Scaffold(
              appBar: AppBar(
                automaticallyImplyLeading: false,
                title: Text('방 코드: ${widget.code}'),
              ),
              body: const Center(child: Text('방이 삭제되었습니다.')),
            );
          }
          if (room.status == RoomStatus.playing) {
            if (room.selectedGameType == 'roulette') {
              return RouletteScreen(code: widget.code, isHost: room.isHost(myUid));
            }
            return CardDrawScreen(code: widget.code, isHost: room.isHost(myUid));
          }
          return Scaffold(
            appBar: AppBar(
              automaticallyImplyLeading: false,
              title: Text(room.roomName),
            ),
            body: _WaitingLobby(code: widget.code, room: room, myUid: myUid),
          );
        },
        loading: () => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
        error: (error, stack) {
          debugPrint('RoomLobbyScreen room stream error: $error');
          return Scaffold(
            body: Center(child: Text('오류: $error')),
          );
        },
      ),
    );
  }
}
```

(이 파일의 나머지 부분 — `_confirm`, `_WaitingLobby` 클래스 — 은 그대로 둔다. `_WaitingLobby`는 이미 `code`를 생성자 파라미터로 받고 있으므로 수정할 필요 없다.)

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/room/room_lobby_screen_test.dart
```

Expected: PASS (기존 테스트 포함 전체 통과)

- [ ] **Step 5: 전체 테스트 스위트 실행 및 정적 분석**

```bash
flutter test
flutter analyze
```

Expected: 모든 테스트 PASS, 새로운 경고 없음

- [ ] **Step 6: 커밋**

```bash
git add lib/src/room/room_lobby_screen.dart test/src/room/room_lobby_screen_test.dart
git commit -m "feat: add a 30-second heartbeat timer to RoomLobbyScreen"
```

---

### Task 3: 수동 검증 (실제 브라우저)

> ⚠️ 이 작업은 사람이 직접 수행해야 합니다.

**Files:** 없음 (검증 전용)

- [ ] **Step 1: 전체 테스트 & 정적 분석**

```bash
flutter test
flutter analyze
```

- [ ] **Step 2: 정상 흐름 확인**

방을 만들고 여러 명이 들어간 채로 30초 이상 그대로 둔다 → 아무도 튕기지 않고 방이 그대로 유지되는지 확인(정상 참가자는 하트비트가 계속 돌아 미응답으로 판정되지 않아야 함).

- [ ] **Step 3: 참가자 탭 종료 시뮬레이션**

Firebase 콘솔에서 특정 참가자 문서의 `lastSeenAt`을 수동으로 11분 전 시각으로 바꾼 뒤, 다른 클라이언트가 그 방을 보고 있는 상태로 최대 30초 기다린다 → 그 참가자가 목록에서 사라지는지 확인. 그 사람이 게임선택자였다면 방장에게 회수되는지 확인.

- [ ] **Step 4: 방장 탭 종료 시뮬레이션 (실제 배포된 Firestore 규칙으로 확인 필수)**

방장의 참가자 문서 `lastSeenAt`을 11분 전으로 바꾼 뒤, **방장이 아닌 다른 참가자의 클라이언트**가 그 방을 보고 있는 상태로 최대 30초 기다린다 → 방 전체가 삭제되고 남아있던 참가자 화면이 첫 화면으로 돌아가는지 확인. 이 삭제는 방장이 아닌 클라이언트가 수행하므로, `firestore.rules`의 `rooms/{code}` `delete` 규칙이 실제 배포된 상태에서도 통과하는지가 핵심이다 — `fake_cloud_firestore`를 쓰는 자동화 테스트는 보안 규칙을 전혀 검사하지 않으므로, 이 흐름은 반드시 실제 Firebase 프로젝트(배포된 규칙)에서 확인해야 한다. `firestore deploy --only firestore:rules`로 규칙을 배포한 뒤 확인할 것.

---

## 다음 계획 (범위 밖)

- Cloud Functions 기반 서버 측 정리
- 말하기/맞추기, 반응/순발력 카테고리의 실제 게임 구현
