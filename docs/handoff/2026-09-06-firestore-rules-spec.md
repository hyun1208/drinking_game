# SPEC · Firestore 보안 규칙 하드닝

작성: 2026-09-06 15:43 KST
작성자: Claude
단계: SPEC
선행 문서: `docs/2026-09-06-improvement-roadmap.md` (Phase 0)

---

## 1. 목표

현재 `firestore.rules`는 **"로그인만 하면 전부 허용"** 이다.
로그인한 아무나 남의 방을 삭제하고, 방장을 탈취하고, 비밀번호를 우회해 입장하고, 게임 결과를 조작할 수 있다.

이 안건은 **Cloud Functions 없이, 규칙과 최소한의 스키마 변경만으로** 이 구멍을 막는다.

---

## 2. 범위

### 포함

- `firestore.rules` 전면 재작성
- 방 비밀번호 스키마 분리 (아래 4장)
- 위 변경에 맞춘 `RoomRepository` · `RoomPassword` 최소 수정
- `@firebase/rules-unit-testing` 기반 규칙 테스트 신규 작성

### 제외 (backlog.md로)

- Cloud Functions 도입
- 익명 로그인
- 홈 화면 전체 방 목록 공개 문제 (P1)
- `pruneStaleParticipants` 서버 이전 (Phase 2) — 단, 6-3의 최소 수정은 포함

---

## 3. 위협 모델

공격자 = **Google 로그인은 되지만 해당 방의 참가자가 아닌 사용자.**
방 코드는 6자리 숫자라 **전수 조회가 현실적으로 가능**하다고 가정한다 (10만 개).

| ID | 공격 | 현재 |
| --- | --- | --- |
| T1 | 모든 방 문서를 읽어 비밀번호 해시 수집 | 가능 |
| T2 | 남의 방 `hostUid`를 자기 uid로 변경 | 가능 |
| T3 | 남의 방 삭제 | 가능 |
| T4 | 참가자 문서를 직접 write → 비밀번호 우회 입장 | 가능 |
| T5 | 남을 강퇴 (참가자 문서 삭제) | 가능 |
| T6 | 게임 문서 직접 수정 → 턴 무시 · 패배자 조작 | 가능 |
| T7 | 잘못된 타입 write → `Room.fromMap`의 `as int` 캐스팅으로 전원 앱 크래시 | 가능 |

---

## 4. 스키마 변경

비밀번호 해시를 클라이언트가 **읽을 수 없는 곳**으로 옮기되, 검증은 규칙 안에서 끝낸다.

```
rooms/{code}                       (read: 로그인 사용자)
  ├ hasPassword:  bool             ★ 신규 — 기존엔 password != null 로 파생했음
  ├ passwordSalt: string | null    ★ 신규 — salt는 비밀이 아니므로 공개해도 무방
  └ password:     삭제             ★ 제거
rooms/{code}/private/auth          (read: 전면 차단, write: 방장만)
  └ passwordHash: string           "v1$<saltHex>$<sha256Hex>"
```

**검증 흐름**

1. 참가자가 방 문서에서 `passwordSalt`를 읽는다 (공개)
2. 클라이언트가 `RoomPassword.hash(입력값, salt: salt)`로 후보 해시를 만든다
3. 참가자 문서 생성 시 `passwordProof` 필드에 그 값을 넣어 보낸다
4. **규칙이** `get(.../private/auth).data.passwordHash` 와 비교해 통과/거부

`RoomPassword.hash(password, salt:)`는 이미 salt 주입을 지원하므로 **`room_password.dart`는 수정 불필요**하다.

> **잔여 위험 (수용):** `passwordProof`가 참가자 문서에 남는다.
> 참가자 문서 읽기를 방 멤버로 제한하므로 외부인은 볼 수 없고, 이미 들어온 멤버에게는 의미가 없다.
> 깔끔한 해법은 Functions callable이며 Phase 2로 미룬다.
> **대안이 있다면 반박 단계에서 제시할 것** (예: 단명 `joinTickets` 서브컬렉션).

---

## 5. 규칙 초안

그대로 쓰라는 뜻이 아니라 **설계 의도의 표현**이다. 문법 오류·에뮬레이터 실패는 Cursor가 고친다.

```js
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function isSignedIn() { return request.auth != null; }
    function uid() { return request.auth.uid; }

    match /users/{userId} {
      allow read, write: if isSignedIn() && uid() == userId;
    }

    match /rooms/{code} {
      function roomDoc() {
        return get(/databases/$(database)/documents/rooms/$(code)).data;
      }
      function isMember() {
        return isSignedIn() && exists(
          /databases/$(database)/documents/rooms/$(code)/participants/$(uid()));
      }
      function changed() {
        return request.resource.data.diff(resource.data).affectedKeys();
      }

      allow read: if isSignedIn();

      allow create: if isSignedIn()
        && request.resource.data.hostUid == uid()
        && request.resource.data.gameSelectorUid == uid()
        && request.resource.data.code == code
        && request.resource.data.status == 'waiting'
        && request.resource.data.roomName is string
        && request.resource.data.roomName.size() > 0
        && request.resource.data.roomName.size() <= 30
        && request.resource.data.hasPassword is bool
        && request.resource.data.roundSettings.totalRounds is int
        && request.resource.data.roundSettings.pickTimeLimitSec is int
        && !('password' in request.resource.data);

      allow update: if
        // 방장: 운영 필드 전반
        (isSignedIn() && resource.data.hostUid == uid() && changed().hasOnly([
          'roomName','status','selectedGameType','gameSelectorUid','hostUid',
          'roundSettings','customMissions','customWords','lastActivityAt','expiresAt'
        ]))
        // 게임 선택자: 게임 시작/전환만
        || (isSignedIn() && resource.data.gameSelectorUid == uid() && changed().hasOnly([
          'status','selectedGameType','lastActivityAt','expiresAt'
        ]))
        // 참가자: 하트비트만
        || (isMember() && changed().hasOnly(['lastActivityAt','expiresAt']));

      allow delete: if isSignedIn() && resource.data.hostUid == uid();

      match /private/{doc} {
        allow read: if false;
        allow write: if isSignedIn() && roomDoc().hostUid == uid();
      }

      match /participants/{pUid} {
        function passwordOk() {
          return roomDoc().hasPassword == false
            || request.resource.data.passwordProof == get(
                 /databases/$(database)/documents/rooms/$(code)/private/auth
               ).data.passwordHash;
        }

        allow get:  if isSignedIn() && (pUid == uid() || isMember());
        allow list: if isMember();

        allow create: if isSignedIn()
          && pUid == uid()
          && roomDoc().status == 'waiting'
          && passwordOk()
          && request.resource.data.nickname is string
          && request.resource.data.nickname.size() > 0
          && request.resource.data.nickname.size() <= 20;

        allow update: if isSignedIn() && pUid == uid()
          && changed().hasOnly(['lastSeenAt','nickname']);

        allow delete: if isSignedIn()
          && (pUid == uid() || roomDoc().hostUid == uid());
      }

      match /game/{document=**} {
        allow read, write: if isMember();
      }
    }
  }
}
```

---

## 6. 예상 함정 — 여기서 깨질 것이다

구현 전에 반드시 읽을 것. 아래 4개는 **거의 확실히 터진다.**

### 6-1. ★ 가장 중요 — `get()`이 대상 문서의 read 규칙을 우회하는가

이 설계 전체가 여기에 걸려 있다. `private/auth`는 `allow read: if false`인데,
규칙 안의 `get()`이 그 문서를 읽을 수 있어야 `passwordOk()`가 동작한다.

내가 아는 바로는 규칙의 `get()`/`exists()`는 **규칙 평가 엔진의 권한 있는 읽기**라 대상 문서의 규칙에 종속되지 않는다.
그러나 공식 문서에서 이 문장을 직접 확인하지 못했다.
[문서](https://firebase.google.com/docs/firestore/security/rules-conditions)가 명시하는 것은 "get()/exists()는 실제 읽기를 수행하며 규칙이 거부해도 과금된다"는 점과 호출 한도뿐이다.

> **Cursor는 이것을 0번 항목으로, 다른 어떤 것보다 먼저 에뮬레이터로 확인할 것.**
> 만약 우회하지 못한다면 5장의 `private/auth` 구조는 폐기하고,
> 해시를 방 문서에 두되 `passwordHash` 필드만 클라이언트가 못 읽게 하는 방법이 없으므로
> **Functions callable 도입을 앞당기는 것으로 사양을 변경**해야 한다. 그 경우 즉시 보고할 것.

### 6-2. ★ `joinRoom`의 배치 쓰기가 깨진다

현재 `RoomRepository.joinRoom`은 한 배치에서 **참가자 생성 + 방 `lastActivityAt` 갱신**을 같이 한다.

```dart
batch.set(roomRef.collection('participants').doc(uid), {...});
_touchActivity(batch, roomRef);   // ← rooms 문서 update
await batch.commit();
```

배치 안의 각 쓰기는 **배치 이전의 커밋된 상태**를 기준으로 독립 평가된다.
그 시점에 참가자 문서는 아직 없으므로 `isMember()`가 `false` → 방 update 거부 → **배치 전체 실패**.

**해결:** `joinRoom`을 2단계로 분리한다. ① 참가자 문서 생성 커밋 → ② 방 `lastActivityAt` 갱신.
②가 실패해도 입장 자체는 성공해야 하므로 ②는 실패를 삼킨다.

> **[2026-09-07 정정 · AUDIT 반영]** 초판은 *"`createRoom`의 배치는 방을 만드는 주체가 곧 방장이라 문제없다"* 고 적었다. **틀렸다.**
> `private/auth` write와 host participant create는 둘 다 `get(rooms/{code})`를 호출하는데,
> 같은 배치 안에서는 방 문서가 아직 커밋 전이라 평가에 실패한다. **`createRoom`도 순차 쓰기 필수.**
> 순차화의 대가로 원자성이 사라지므로, 중간 실패 시 고아 방(특히 `hasPassword: true`인데 `private/auth` 없음 → 아무도 입장 불가)을 처리할 보상 로직을 검토할 것.

### 6-3. `pruneStaleParticipants`가 비방장 클라이언트에서 실패한다

이 함수는 **모든 클라이언트가 30초마다** 실행하며, 남의 참가자 문서를 삭제하고 `gameSelectorUid`를 갱신한다.
새 규칙에서 이는 방장만 가능하다.

**해결(이번 범위):** 방장 클라이언트에서만 호출하도록 `RoomLobbyScreen`의 하트비트 타이머를 수정한다.
`touchLastSeen`은 전원 유지. 서버 이전은 Phase 2.

> **[2026-09-07 정정 · AUDIT 반영]** 이 조치에는 예측하지 못한 부작용이 있다.
> `pruneStaleParticipants`의 *"호스트가 stale이면 방 삭제"* 분기는 **호스트 클라이언트만 prune을 호출하게 된 순간 영구히 실행되지 않는 죽은 코드**가 된다.
> 유령 방이 `expiresAt` TTL에만 의존하게 되므로, **Firebase 콘솔에 TTL 정책이 실제로 설정되어 있는지 먼저 확인**할 것 (로드맵 A7).

### 6-4. `deleteRoom`이 방장 아닌 경우 조용히 실패한다

`deleteRoom`은 참가자·게임 서브컬렉션을 전부 지운다. 새 규칙에서 방장만 가능하다.
현재 UI는 방장에게만 「방 삭제」를 노출하므로 정상 경로는 안전하지만,
**호스트가 위임된 직후의 경합**은 테스트로 확인할 것.

### 6-5. 기타

- **레거시 방 문서**: `password` 평문/해시를 가진 기존 방은 `hasPassword` 필드가 없어 `passwordOk()`가 터진다.
  단, 방은 1시간 만료(`expiresAt`)이므로 **마이그레이션 없이 배포 시점 이후 자연 소멸**로 처리한다. 이 판단이 맞는지 확인할 것.
- **`get()` 호출 한도**: 단일 문서 요청 10회, 배치/트랜잭션 20회. 참가자 생성 시 최대 2회로 여유 있음.
  > **[2026-09-07 정정 · AUDIT 반영]** 참가자 생성만 보고 "여유 있음"으로 판단한 것은 성급했다.
  > **`deleteRoom`은 참가자·private·cards·history·guesses를 한 배치로 지우며, 각 쓰기가 `roomDoc()` get 또는 `isMember()` exists를 1회씩 유발한다.**
  > 6인 방에 cards 6 + history 6이면 19회로 한도 20에 한 칸 남는다 → 인원이나 라운드가 늘면 **방 삭제가 통째로 실패**한다.
  > `game_repository`의 `_clearCollection(_historyRef)`도 같은 이유로 history 20건 초과 시 `startGame`이 실패한다. 배치를 쪼갤 것.
- **과금**: 참가자 입장마다 `get()` 2회가 읽기로 과금된다. 수용 가능.
- **`allow list`**: 참가자 목록 조회는 `list`로 분리했다. `pUid == uid()`는 컬렉션 쿼리에서 평가 불가하므로
  `list`에는 넣지 않았다 — 이 분리가 `watchParticipants`를 깨지 않는지 확인할 것.

---

## 7. 수용 기준

Cursor는 아래를 **에뮬레이터 테스트로 구현하고, 실행 결과 원문을 build 문서에 붙인다.**
`A` = 방장, `B` = 참가자, `X` = 로그인했지만 그 방과 무관한 제3자.

| # | 시나리오 | 기대 |
| --- | --- | --- |
| 0 | 규칙 내 `get()`이 `allow read: if false`인 `private/auth`를 읽는다 | **성공** (실패 시 6-1대로 즉시 보고) |
| 1 | X가 `rooms/{code}` 읽기 | 성공 (방 목록 기능 유지) |
| 2 | X가 `rooms/{code}/private/auth` 직접 읽기 | `PERMISSION_DENIED` (T1) |
| 3 | X가 `rooms/{code}.hostUid`를 자기 uid로 update | `PERMISSION_DENIED` (T2) |
| 4 | X가 `rooms/{code}` delete | `PERMISSION_DENIED` (T3) |
| 5 | A가 자기 방 delete | 성공 |
| 6 | X가 비밀번호 방에 `passwordProof` 없이 참가자 생성 | `PERMISSION_DENIED` (T4) |
| 7 | X가 **틀린** `passwordProof`로 참가자 생성 | `PERMISSION_DENIED` (T4) |
| 8 | X가 **맞는** `passwordProof`로 참가자 생성 | 성공 |
| 9 | X가 비밀번호 **없는** 방에 참가자 생성 | 성공 |
| 10 | X가 B의 참가자 문서 delete | `PERMISSION_DENIED` (T5) |
| 11 | A가 B의 참가자 문서 delete (강퇴) | 성공 |
| 12 | B가 자기 참가자 문서 delete (나가기) | 성공 |
| 13 | X가 `rooms/{code}/game/current` write | `PERMISSION_DENIED` (T6) |
| 14 | B가 `rooms/{code}/game/current` write | 성공 |
| 15 | X가 참가자 컬렉션 list | `PERMISSION_DENIED` |
| 16 | B가 참가자 컬렉션 list | 성공 |
| 17 | A가 `roomName`을 31자로 create | `PERMISSION_DENIED` (T7) |
| 18 | A가 `roundSettings.totalRounds`를 문자열로 create | `PERMISSION_DENIED` (T7) |
| 19 | A가 `hostUid`를 B로 update (방장 위임) | 성공 |
| 20 | 게임 선택자 B가 `status`·`selectedGameType` update | 성공 |
| 21 | 게임 선택자 B가 `hostUid` update | `PERMISSION_DENIED` |
| 22 | 참가자 B가 `lastActivityAt`만 update | 성공 |
| 23 | 참가자 B가 `lastActivityAt` + `roomName` 동시 update | `PERMISSION_DENIED` |

### 회귀 기준

| # | 항목 | 기대 |
| --- | --- | --- |
| R1 | `flutter analyze` | 경고 0 |
| R2 | `flutter test` | 기존 70여 개 파일 전부 통과 |
| R3 | 실제 앱 스모크: 방 생성 → 코드로 참가 → 목록에 2명 → 눈치게임 시작 → 대기실 복귀 | 정상 |
| R4 | 비밀번호 방 생성 → 올바른 비번 참가 성공 / 틀린 비번 실패 | 정상 |

**R3·R4는 `fake_cloud_firestore`가 규칙을 평가하지 않으므로 반드시 에뮬레이터 또는 실기기로 확인할 것.**
기존 테스트가 전부 통과한다는 사실은 규칙이 안전하다는 근거가 **되지 않는다.**

> **[2026-09-07 추가 · AUDIT 반영]** 위 23개 기준은 **create 경로만** 타입 검증하고, **update 경로·기존 앱의 쓰기 경로 전반**을 비웠다.
> 그 공백에서 High 2건(방 삭제 실패 · 비방장 게임선택자의 커스텀 미션 추가 불가)이 나왔다.
> **추가 기준 24–31은 `2026-09-07-firestore-rules-audit.md` §5를 따른다.**
> 이후 모든 SPEC은 수용 기준에 **"기존 앱 코드의 모든 쓰기 경로를 새 규칙으로 1회씩 통과시킨다"** 를 표준 항목으로 포함한다.

---

## 8. 산출물

```
firestore.rules                                (재작성)
firestore.indexes.json                         (필요 시)
firebase.json                                  (emulators 블록 추가)
test_rules/                                    (신규 — Node, @firebase/rules-unit-testing)
  ├ package.json
  └ rules.test.js
lib/src/room/room_repository.dart              (joinRoom 2단계 분리, 비번 스키마)
lib/src/room/room.dart                         (hasPassword / passwordSalt 파싱)
lib/src/room/room_lobby_screen.dart            (prune은 방장만)
docs/handoff/2026-09-06-firestore-rules-build.md
```

---

## 9. Cursor에게

1. **6-1을 가장 먼저 검증할 것.** 여기서 결과가 갈리면 나머지 설계가 바뀐다.
2. 5장 규칙 초안은 문법 검증을 거치지 않았다. 오류가 있으면 고치되, **설계 의도(누가 무엇을 할 수 있는가)는 바꾸지 말 것.** 의도를 바꿔야 한다고 판단되면 반박으로 남길 것.
3. 7장 수용 기준을 **줄이지 말 것.** 통과가 어려우면 실패로 보고할 것.
4. 범위 밖 개선은 `docs/handoff/backlog.md`에 한 줄로만 남길 것.
5. build 문서에 **실행 결과 원문**을 붙일 것. "통과했습니다"는 근거가 아니다.

---

작성: 2026-09-06 15:43 KST

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-06-firestore-rules-spec.md
```
