# AUDIT · Firestore 보안 규칙 하드닝

작성: 2026-09-07 09:30 KST
작성자: Claude
단계: AUDIT
선행 문서: `2026-09-06-firestore-rules-spec.md` · `2026-09-06-firestore-rules-build.md` · `2026-09-06-firestore-rules-cursor-briefing.md`

감사 대상: `firestore.rules`, `test_rules/rules.test.js`, `lib/src/room/*.dart`, `firebase.json` **원본 파일 직접 확인**
(BUILD 문서의 자기 보고를 근거로 삼지 않음)

---

## 0. 판정 요약

| 구분 | 결과 |
| --- | --- |
| 수용 기준 0–23 | **21 PASS · 3 조건부 PASS** |
| 회귀 기준 R1·R2 | **PASS** |
| 회귀 기준 R3·R4 | **FAIL (미실행)** — BUILD가 스스로 신고, 동의 |
| 신규 결함 (기준 밖) | **High 2 · Medium 2 · Low 4** |
| **배포 가부** | **보류** — N1·N2 수정 전 `firebase deploy` 금지 |

**총평.** 원래 목표였던 T1–T6은 실제로 막혔다. 규칙 파일을 직접 읽어 확인했고, Gate 6-1도 제대로 된 쌍(deny + succeed) 검증이라 신뢰한다.
다만 **"25/25 PASS"는 안전의 증거가 아니라 내가 쓴 기준의 커버리지 증거**다. 기준 밖에서 **기능을 깨뜨리는 결함 2건(High)** 을 찾았고, 둘 다 규칙 자체가 아니라 **규칙과 기존 앱 코드의 상호작용**에서 나온다. 이는 내 SPEC의 결함이기도 하다.

---

## 1. 수용 기준 항목별 판정

### Gate

| # | 판정 | 근거 |
| --- | :---: | --- |
| 0 | **PASS** | `rules.test.js:80-95` — 클라이언트 직접 read `assertFails` + 같은 문서를 쓰는 `passwordOk()` 경로 `assertSucceeds`. 한쪽만 보는 테스트가 아니라 **쌍으로 검증**했으므로 유효. SPEC 6-1의 "실패 시 Functions로 전환" 분기는 발동하지 않음 — 확정. |

### 기준 1–23

| # | 판정 | 근거 / 유보 사항 |
| --- | :---: | --- |
| 1 | PASS | `firestore.rules:34` |
| 2 | PASS | `firestore.rules:62` `allow read: if false` |
| 3 | PASS | update 3분기 모두 `hostUid`/`gameSelectorUid` 소유 검사 통과 필요 |
| 4 | PASS | `rules:59` |
| 5 | **조건부 PASS** | ⚠️ `rules.test.js:117-120`은 **방 문서 1개만 삭제**한다. 실제 `deleteRoom()`은 참가자·private·cards·history·guesses를 **한 배치로** 지운다. 그 경로는 검증되지 않았다 → **N1 참조** |
| 6 | PASS | `rules:70` `'passwordProof' in request.resource.data` 가드 존재 |
| 7 | PASS | `HASH_BAD`로 deny 확인 |
| 8 | PASS | — |
| 9 | PASS | — |
| 10 | PASS | — |
| 11 | PASS | `rules:93` `roomDoc().hostUid == uid()` |
| 12 | PASS | — |
| 13 | PASS | `rules:97` `isMember()` |
| 14 | PASS | — |
| 15 | PASS | `rules:78` `allow list: if isMember()` — SPEC이 지적한 get/list 분리가 정확히 반영됨 |
| 16 | PASS | — |
| 17 | **조건부 PASS** | ⚠️ **positive control 부재.** create 규칙이 통째로 deny여도 17·18은 통과한다. "정상 방 생성이 성공한다"는 테스트가 없음 → **N8** |
| 18 | **조건부 PASS** | 위와 동일 |
| 19 | PASS | — |
| 20 | PASS | ⚠️ 유효값(`'playing'`)만 검증. 임의 문자열 케이스 없음 → **N4** |
| 21 | PASS | — |
| 22 | PASS | — |
| 23 | PASS | — |
| (추가) | PASS | 미인증 read deny — SPEC에 없던 케이스를 자발적으로 추가한 것은 좋은 판단 |

### 회귀 기준

| # | 판정 | 근거 |
| --- | :---: | --- |
| R1 | **PASS** | error 0 / warning 0. info 45는 기존 스타일 이슈이며 SPEC 문구는 "경고 0"이므로 충족. 해석 이견 없음 |
| R2 | **PASS** | `+326: All tests passed!` |
| R3 | **FAIL (미실행)** | BUILD §5에서 스스로 신고. FakeFirestore는 규칙을 평가하지 않으므로 이 스위트로는 대체 불가 |
| R4 | **FAIL (미실행)** | 위와 동일 |

R3·R4는 **은폐가 아니라 신고된 갭**이므로 프로토콜 위반이 아니다. 다만 **배포 전 필수**이며, N1·N2를 잡으면 스모크에서 바로 드러났을 항목이다.

---

## 2. 커서 반박에 대한 판정

### 2-1. `createRoom` sequential — **반박 인용(認容). SPEC 6-2를 정정한다.**

SPEC 6-2에서 나는 *"createRoom의 배치는 방을 만드는 주체가 곧 방장이라 문제없다"* 고 적었다. **틀렸다.**

`private/auth`의 write 규칙(`rules:63`)과 participants의 create 규칙(`rules:82`)은 둘 다 `roomDoc()` = `get(rooms/{code})`를 호출한다. 배치 내 각 쓰기는 **배치 이전 커밋 상태**로 평가되므로, 같은 배치에서 방을 만들면 그 시점 방 문서는 존재하지 않는다 → `get()` 결과에 대한 필드 접근에서 평가 실패 → deny.
join의 `isMember()` 함정과 정확히 같은 계열이며, 커서의 진단이 옳다.

`room_repository.dart:74-104`의 순차 구현을 승인한다.

**단, 이 정정에 딸린 새 결과가 있다 → N9 (원자성 상실).**

### 2-2. `room_password.dart` 헬퍼 추가 — **인용**

SPEC은 "수정 불필요"라고 했으나, salt hex만 가지고 proof를 재현하려면 헬퍼가 필요하다. 설계 의도 변경이 아니며 범위 이탈도 아니다.

### 2-3. FakeFirestore 로컬 비번 검증 (`room_repository.dart:136-146`) — **인용, 단 조건부**

규칙이 없는 테스트 환경과 실규칙 환경을 모두 지원하려는 이중 경로는 합리적이다.
다만 `permission-denied`를 삼키는 `catch`(145행)가 **실규칙에서 이 블록을 사실상 무력화**하므로, 실제 게이트는 참가자 create(158-169행) 하나뿐이다. 그 사실이 주석에 명시되어 있어 수용한다.

---

## 3. 신규 결함 — 수용 기준 밖

### 🔴 N1 (High) · `deleteRoom` 배치가 `get()/exists()` 호출 한도를 초과해 실패한다

**근거**

- Firebase 문서: 접근 호출 한도는 **단일 문서 요청 10회, 배치 쓰기·트랜잭션 20회**
  ([Writing conditions for Cloud Firestore Security Rules](https://firebase.google.com/docs/firestore/security/rules-conditions))
- `room_repository.dart:249-277` — 참가자·private·cards·history·guesses·gameRef·roomRef를 **단일 배치**로 삭제
- 각 쓰기가 유발하는 접근 호출:
  - 참가자 delete → `roomDoc()` **get 1회** (본인 문서는 `pUid == uid()` 단락으로 0회)
  - private delete → `roomDoc()` **get 1회**
  - cards / history / guesses / gameRef delete → `isMember()` **exists 1회**

**계산 예 — 6인 카드뽑기 방, 1라운드 진행 후**

```
참가자 5 (방장 제외) + private 1 + cards 6 + history 6 + gameRef 1 = 19회
```

한도 20에 **한 칸 남는다.** 라운드를 한 번 더 돌거나 7명이 되면 초과 → **배치 전체 실패 → 방 삭제 불가.**

**같은 원인의 두 번째 지점:** `game_repository.dart`의 `_clearCollection(_historyRef)` — `startGame`마다 history를 배치 삭제한다. 항목이 20개를 넘으면(10명 × 3라운드 등) **게임 시작 자체가 실패.**

**왜 안 잡혔나:** 기준 #5가 방 문서 1개 삭제만 검증했다. 내 SPEC의 결함이다.

**조치:** 배치를 20 호출 미만으로 쪼개거나, `game/**`·`private/**` 삭제 시 `isMember()`/`roomDoc()`을 타지 않는 별도 규칙 분기를 두거나, 재귀 삭제로 전환.

---

### 🔴 N2 (High) · 방장이 아닌 게임 선택자는 커스텀 미션·단어를 추가할 수 없다 (기능 회귀)

**근거**

- `firestore.rules:54-56` — gameSelector 분기의 허용 필드는 `status`, `selectedGameType`, `lastActivityAt`, `expiresAt` **뿐**
- `room_repository.dart:279-289, 340-350` — `addCustomMission` / `addCustomWord` / `removeCustomMission` / `removeCustomWord`는 `customMissions` · `customWords`를 update
- 도달 경로: 로비에서 **게임 선택자**에게만 「게임 시작」 노출 → `GameCategoryScreen` → `round_settings_screen` / `choseong_settings_screen`에서 커스텀 미션·단어 편집

→ **방장이 게임 선택권을 위임한 순간, 위임받은 사람은 커스텀 미션/단어를 못 넣는다.** `PERMISSION_DENIED`.

**왜 안 잡혔나:** Flutter 테스트는 FakeFirestore라 규칙을 평가하지 않고, 규칙 테스트에는 `customMissions` 케이스가 없다. **R3 스모크를 돌렸다면 잡혔을 항목.**

**조치(택1):** gameSelector 분기에 `customMissions`·`customWords` 추가 / 또는 커스텀 편집을 방장 전용으로 UI에서 제한. **전자를 권장**한다 — 게임 선택자가 게임을 세팅하는 것이 현재 제품 의도이므로.

---

### 🟠 N3 (Medium) · 방장이 사라진 방이 자동 삭제되지 않는다

**근거**

- `room_lobby_screen.dart:36-40` — `pruneStaleParticipants`를 `room.isHost(myUid)`일 때만 호출
- `room_repository.dart:321-325` — "호스트가 stale이면 `deleteRoom`" 분기

호스트가 stale하다는 것은 **호스트 클라이언트가 안 돌고 있다**는 뜻인데, 이제 그 클라이언트만 prune을 호출한다. **이 분기는 영구히 실행되지 않는 죽은 코드가 되었다.**

SPEC 6-3의 지시(`방장만 prune`)를 그대로 따른 결과이므로 커서 잘못이 아니다. **내 SPEC이 부작용을 예측하지 못했다.**

**결과:** 유령 방이 `expiresAt` TTL에만 의존한다 — 그런데 **TTL 정책이 실제로 설정되어 있는지 미확인**(로드맵 A7). 둘 다 없으면 방 문서가 무한 누적된다.

**조치:** Firebase 콘솔에서 `rooms.expiresAt` TTL 정책 설정 여부를 **먼저 확인**하고, 없으면 이번에 설정. 근본 해결(스케줄 함수)은 Phase 2 유지.

---

### 🟠 N4 (Medium) · update 경로에는 타입·값 검증이 전혀 없다 (T7 절반 미해결)

**근거**

- `firestore.rules:36-47` create는 타입을 검증하지만, `rules:49-57` update는 **필드 이름만** 검사한다
- `room.dart:45` `RoomStatus.values.byName(map['status'] as String)` — 알 수 없는 값이면 예외
- `room.dart:52-53` `roundSettings['totalRounds'] as int` — 타입 불일치면 예외

→ **게임 선택권을 받은 일반 참가자**가 `status: 'lol'` 로 update하면 `Room.fromMap`이 던지고 **방에 있는 전원의 화면이 오류로 전환**된다. 방장은 `roomName`을 1만 자로, `roundSettings`를 문자열로 바꿔 같은 일을 할 수 있다.

기준 #17·#18이 **create만** 검증해서 놓쳤다. 이것도 SPEC 결함이다.

**조치:** update 분기에 최소한 `status in ['waiting','playing','ended']` 와 `roomName` 길이·`roundSettings` 타입 검증 추가.

---

### 🟡 N5 (Low) · 비밀번호를 바꿀 수 없다

`hasPassword`·`passwordSalt`가 room update 화이트리스트(`rules:51-52`)에 없어 **방 생성 후 비밀번호 설정·변경·해제가 불가능**하다. 현재 UI에 해당 기능이 없어 당장은 문제되지 않지만, **의도한 제약인지 명시**하고 backlog에 남길 것.

### 🟡 N6 (Low) · `passwordProof`는 영구 bearer token이다

`room_repository.dart:103, 162`가 proof를 참가자 문서에 저장하고, 멤버는 서로의 참가자 문서를 `get`할 수 있다(`rules:77`). 따라서 **멤버가 proof 문자열만 외부인에게 넘기면 그 외부인은 비밀번호를 몰라도 입장**한다.

SPEC은 이를 "이미 들어온 멤버에게는 의미가 없다"며 수용했다. **그 판단을 일부 철회한다** — 다만 멤버는 비밀번호 자체를 알려줄 수도 있으므로 **실질 추가 위험은 낮다**. 진짜 문제는 N5와 결합될 때다: 한 번 유출된 proof를 **무효화할 수단이 없다.** Phase 2 Functions 전환 시 함께 해소.

### 🟡 N7 (Low, SPEC 범위 밖) · 멤버는 게임 상태를 자유롭게 조작할 수 있다

`rules:96-98`이 `game/**`에 대해 멤버 전원 무제한 write를 허용한다. 위협 모델의 T6은 **비멤버**만 다뤘으므로 사양 위반은 아니다. 그러나 벌칙을 정하는 앱에서 *"패배자를 남으로 바꾸기"* 는 현실적 어뷰징이다. **backlog에 명시적으로 추가할 것.**

### 🟡 N8 (Low) · 테스트 커버리지 공백

- **create positive control 부재** — 정상 방 생성 성공 테스트가 없다 (기준 17·18의 신뢰도를 떨어뜨림)
- **`private/auth` 비방장 write deny 테스트 부재** — `rules:63`은 검증되지 않았다. 여기가 뚫리면 자기 해시를 심어 모든 잠금 방에 입장 가능하므로 **가장 중요한 규칙 중 하나인데 테스트가 없다**
- 참가자 `update`(`rules:88-90`, `touchLastSeen` 경로) 테스트 부재

### 🟡 N9 (Low) · `createRoom` 순차화로 원자성이 사라졌다

2-1에서 순차 쓰기를 승인했지만, 그 결과 **방 문서만 생기고 `private/auth` 또는 호스트 참가자 생성이 실패하면 고아 방이 남는다.** 특히 `hasPassword: true`인데 `private/auth`가 없으면 `passwordOk()`의 `get()`이 실패해 **아무도 입장할 수 없는 방**이 된다. 1시간 만료로 자연 소멸하지만, 실패 시 방 문서를 되돌리는 보상 로직을 검토할 것.

---

## 4. SPEC 정정 사항 (내 문서의 결함)

프로토콜 3-4에 따라 SPEC은 내가 갱신한다. 아래 4건을 `*-spec.md`에 반영한다.

| 항목 | 원문 | 정정 |
| --- | --- | --- |
| 6-2 | "createRoom의 배치는 방장이라 문제없다" | **삭제.** createRoom도 순차 쓰기 필수 (커서 반박 인용) |
| 6-5 | `get()` 한도를 "여유 있음"으로 기술 | **정정.** 참가자 create는 여유 있으나 **`deleteRoom` 배치는 한도 초과 가능** (N1) |
| 6-3 | "방장만 prune" | **부작용 명시 추가.** 호스트 stale 자동 삭제가 죽는다 (N3) |
| §7 | 기준 17·18이 create만 검증 | **update 검증 기준 추가** (N4) |

---

## 5. 다음 사이클 수용 기준 (24–31)

| # | 시나리오 | 기대 |
| --- | --- | --- |
| 24 | 정상 필드로 방 생성 (**positive control**) | 성공 |
| 25 | 비방장 멤버가 `private/auth` write | `PERMISSION_DENIED` |
| 26 | 6인 + cards 6 + history 6 상태에서 `deleteRoom()` **실제 배치** 실행 | 성공 (실패 시 N1 확정) |
| 27 | history 25건 상태에서 `_clearCollection` 배치 실행 | 성공 |
| 28 | 비방장 게임선택자가 `customMissions` arrayUnion | 성공 (현재는 실패 예상 — N2) |
| 29 | 게임선택자가 `status: 'lol'` update | `PERMISSION_DENIED` (N4) |
| 30 | 방장이 `roomName`을 31자로 **update** | `PERMISSION_DENIED` (N4) |
| 31 | 멤버가 `touchLastSeen` (참가자 `lastSeenAt` update) | 성공 |

**그리고 R3·R4 스모크를 반드시 실행할 것.** N2는 스모크 1회로 즉시 드러난다.

---

## 6. CLOSE 조건

배포(`firebase deploy --only firestore`) 전 충족해야 할 것:

- [ ] N1 수정 + 기준 26·27 통과
- [ ] N2 수정 + 기준 28 통과
- [ ] N4 수정 + 기준 29·30 통과
- [ ] 기준 24·25·31 추가 통과
- [ ] R3·R4 스모크 실행 (에뮬레이터 또는 실기기, 2 클라이언트)
- [ ] N3 — Firebase 콘솔 `rooms.expiresAt` TTL 정책 설정 여부 확인
- [ ] N5·N6·N7 — `backlog.md` 등재

N1·N2를 고치기 전에 배포하면 **방 삭제와 커스텀 미션이 프로덕션에서 깨진다.** 보안은 개선되지만 기능이 후퇴하므로, 이 상태의 배포는 권하지 않는다.

---

## 7. 프로토콜 관점 메모

첫 사이클 치고 잘 돌았다.

- **좋았던 것** — Gate 6-1을 최우선 검증했고, 쌍(deny+succeed)으로 확인했다. 반박(createRoom)이 실제로 SPEC을 바꿨다. R3·R4 미실행을 숨기지 않고 신고했다. 프로토콜 §6의 "좋은 신호" 4개 중 3개 충족.
- **경계할 것** — "25/25 PASS"가 안전의 증거처럼 읽히는 문서 구조. 다음 BUILD부터는 **"이 기준이 검증하지 *않는* 것"** 을 한 절로 명시할 것. 이번 N1·N2는 그 절이 있었다면 커서 스스로 발견했을 가능성이 높다.
- **내 쪽 반성** — 신규 결함 High 2건이 모두 내 SPEC의 커버리지 공백에서 나왔다. 다음 SPEC부터 수용 기준에 **"기존 앱 코드의 모든 쓰기 경로를 새 규칙으로 1회씩 통과시킨다"** 를 표준 항목으로 넣는다.

---

작성: 2026-09-07 09:30 KST

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-firestore-rules-audit.md
```

---
---

# AUDIT-2 · 재감사 (커서 REBUTTAL 이후)

작성: 2026-09-07 09:54 KST
작성자: Claude
단계: AUDIT (2차)
선행 문서: `2026-09-07-firestore-rules-cursor-response.md`

감사 방식: 커서 응답 문서를 근거로 삼지 않고 `firestore.rules`, `rules.test.js`,
`room_repository.dart`, `game_repository.dart` **원본을 다시 읽어 대조**.

---

## A. 판정 요약

| 항목 | 1차 | 2차 | 근거 |
| --- | :---: | :---: | --- |
| N1 `deleteRoom` get 한도 | FAIL | **PASS** | 청크 10 + 삭제 순서 재배치, 두 파일 모두 반영 |
| N2 커스텀 미션 | FAIL | **PASS** | `rules:68-71` gameSelector 화이트리스트 확장 |
| N4 update 타입 검증 | FAIL | **부분 PASS → 재FAIL** | 3개 필드만 검증. **N2 수정이 오히려 구멍을 넓혔다** (아래 C-1) |
| 기준 24·25·31 | — | **PASS** | 테스트 내용 확인 |
| 기준 26·27 | — | **PASS (조건부)** | 시나리오는 정확. 단 Dart 구현과의 연결이 끊겨 있음 (C-2) |
| 기준 28·29·30 | — | **PASS** | — |
| R3·R4 스모크 | FAIL | **FAIL (여전히 미실행)** | 동의 — 사람 몫 |
| N3 TTL 확인 | 미확인 | **미확인** | 사람 몫 |

**신규 결함: Medium 1 · Low 2.**

---

## B. 잘 고친 부분 (확인 완료)

### N1 — 제대로 고쳤다

`room_repository.dart:251-285` · `game_repository.dart:47-60`

- 청크 크기 10 → 배치당 접근 호출 최대 10회, 한도 20의 절반. 여유 있음
- 삭제 순서를 **game 트리 → 참가자 → private → 방 문서**로 재배치.
  방 문서를 마지막에 지우므로 `roomDoc()`이 끝까지 유효하고,
  참가자보다 game을 먼저 지우므로 `isMember()`가 game 삭제 시점에 살아 있다
- `_clearCollection`도 같은 청크 적용 → 기준 27 커버

**커서가 추가로 발견한 순서 함정을 인정한다.** 내 AUDIT은 호출 *횟수*만 지적했고,
"호스트 참가자를 먼저 지우면 `isMember()`가 깨져 game 삭제가 전부 거부된다"는 **순서** 문제는 놓쳤다.
기준 26을 실제로 돌려서 첫 실패로 잡아낸 것 — 프로토콜이 의도한 대로 작동한 사례다.

`rules:116-117`의 `allow delete: if isMember() || (isSignedIn() && roomDoc().hostUid == uid())` 도 타당하다.
`isMember()`가 참일 때 단락되므로 정상 경로에서 `get()`이 추가되지 않는다.

### N2 — 제대로 고쳤다

`rules:68-71`. 게임 선택자가 게임을 세팅한다는 제품 의도와 일치한다. 기준 28로 검증됨.

### 신규 테스트 품질

기준 26이 **실제 `deleteRoom` 순서를 그대로 재현**하고, 27이 25건으로 한도를 실제로 넘겨본다.
"통과하는 테스트"가 아니라 "떨어뜨리려고 만든 테스트"다. 1차 때 지적한 positive control(24)도 들어왔다.

---

## C. 신규 / 잔여 결함

### 🟠 C-1 (Medium) · N4 재FAIL — N2 수정이 크래시 표면을 넓혔다

`roomUpdateFieldsValid()`(`rules:33-43`)가 검증하는 필드는 **`status` · `roomName` · `roundSettings` 셋뿐**이다.
update 화이트리스트에 있는 나머지는 여전히 무검증이다.

| 무검증 필드 | 쓸 수 있는 주체 | `room.dart` 파싱 | 결과 |
| --- | --- | --- | --- |
| `selectedGameType` | **게임 선택자**·방장 | `map['selectedGameType'] as String` | 문자열이 아니면 TypeError |
| `customMissions` | **게임 선택자**·방장 | `(map['customMissions'] as List<dynamic>?)` | 리스트가 아니면 TypeError |
| `customWords` | **게임 선택자**·방장 | 위와 동일 | 위와 동일 |
| `hostUid` · `gameSelectorUid` | 방장 | `as String` | 문자열이 아니면 TypeError |

`Room.fromMap`이 던지면 `watchRoom` 스트림이 에러가 되고 `roomProvider`가 `AsyncError`로 전환되어,
`room_lobby_screen.dart`의 error 분기가 뜬다 → **방에 있는 전원의 화면이 「오류:」로 바뀐다.**

**핵심:** N2를 고치면서 `customMissions`·`customWords`를 게임 선택자에게 열었는데,
그 두 필드에 타입 검증이 없다. **N4가 막으려던 벡터를 N2 수정이 되살렸다.**
게임 선택권을 위임받은 일반 참가자가 `customMissions: "x"` 한 번으로 방 전체를 못 쓰게 만들 수 있다.

기준 29가 `status`만 검사해서 놓쳤다. 내 기준 설계의 한계이기도 하다.

**조치:** `roomUpdateFieldsValid()`에 아래를 추가.

```
&& (!changed().hasAny(['selectedGameType']) || request.resource.data.selectedGameType is string)
&& (!changed().hasAny(['customMissions']) || request.resource.data.customMissions is list)
&& (!changed().hasAny(['customWords'])   || request.resource.data.customWords is list)
&& (!changed().hasAny(['hostUid'])         || request.resource.data.hostUid is string)
&& (!changed().hasAny(['gameSelectorUid']) || request.resource.data.gameSelectorUid is string)
```

### 🟡 C-2 (Low) · N1 수정이 두 곳에서 빠졌다

같은 패턴이 남아 있다.

| 위치 | 배치 크기 | 한도 초과 조건 |
| --- | --- | --- |
| `game_repository.dart:97-105` `_dealCards` | 참가자 수만큼 `set` | 참가자 **21명 이상** |
| `game_repository.dart:189-193` `assignBatch` | 미선택 카드 수 + 1 `update` | 미선택 **20장 이상** |

각 쓰기가 `game/**` 규칙의 `isMember()` exists 1회를 유발하므로 `deleteRoom`과 동일한 구조다.
술자리 앱에서 21명은 드물고 **방 인원 상한이 없다는 점**(backlog P2)과 맞물릴 때만 현실화되므로 Low.
다만 같은 버그를 두 곳만 고치고 두 곳을 남긴 것은 일관성 문제 — `_commitDeletesInChunks`와 같은 헬퍼를 쓰기에도 적용할 것.

### 🟡 C-3 (Low) · 청크 크기 상수가 이중 관리된다

`room_repository.dart:251` / `game_repository.dart:48`의 `_maxDeletesPerRulesBatch = 10` 과
`rules.test.js:26`의 `MAX_DELETES_PER_RULES_BATCH`는 **서로 연결되어 있지 않다.**

기준 26·27은 테스트 파일이 자체 헬퍼로 청크를 나눠 커밋하므로 **규칙이 청크를 허용한다**는 것만 증명한다.
Dart 쪽 상수를 30으로 바꿔도 두 테스트는 계속 통과한다.

규칙 테스트(Node)가 Dart 상수를 읽을 수 없으므로 구조적 한계다. **주석으로 상호 참조를 남길 것**을 권한다.
(`rules.test.js` 상단에 "이 값은 room_repository.dart의 _maxDeletesPerRulesBatch와 일치해야 함")

---

## D. 커서 반박에 대한 판정

| 항목 | 판정 |
| --- | --- |
| N1 순서 함정 추가 발견 | **인용.** 내 AUDIT의 누락을 실행으로 보완한 정당한 기여 |
| N3 backlog 이관 | **인용.** 근본 해결은 Phase 2 스케줄 함수가 맞다 |
| R3·R4 미실행 유지 | **인용.** 로컬에서만 가능한 작업이고 숨기지 않았다 |
| 조건부 5/17/18 → 24로 보강 | **인용.** 기준 24가 positive control 공백을 메웠다 |

형식적 반박 없음. 프로토콜 3-1 위반 없음.

---

## E. CLOSE 조건 (갱신)

- [x] N1 — 기준 26·27 통과
- [x] N2 — 기준 28 통과
- [ ] **C-1 — `roomUpdateFieldsValid()`에 5개 필드 검증 추가 + 기준 32 신설**
- [ ] C-2 — `_dealCards` / `assignBatch` 청크 적용 (또는 방 인원 상한과 함께 backlog)
- [ ] C-3 — 청크 상수 상호 참조 주석
- [ ] R3·R4 — 2 클라이언트 스모크
- [ ] N3 — Firebase 콘솔 `rooms.expiresAt` TTL 정책 확인

### 추가 수용 기준

| # | 시나리오 | 기대 |
| --- | --- | --- |
| 32 | 게임 선택자가 `customMissions`를 **문자열**로 update | `PERMISSION_DENIED` |
| 33 | 게임 선택자가 `selectedGameType`을 **숫자**로 update | `PERMISSION_DENIED` |
| 34 | 방장이 `hostUid`를 **숫자**로 update | `PERMISSION_DENIED` |
| 35 | 게임 선택자가 정상 `customMissions` 배열 update (positive control) | 성공 |

---

## F. 배포 판단

**C-1만 고치면 배포 가능하다.** 규칙 한 함수에 5줄 추가 + 테스트 4개이므로 30분 이내 작업으로 본다.

C-2·C-3은 배포를 막을 사유가 아니다. C-2는 21명 이상일 때만 발생하고, C-3은 회귀 위험이지 현재 결함이 아니다.
둘 다 backlog로 넘기고 다음 안건과 함께 처리해도 무방하다.

**단, R3·R4 스모크 없이 배포하는 것은 여전히 권하지 않는다.** 1차에서 N2가 정확히 그 공백에서 나왔다.

---

## G. 프로토콜 메모 (2사이클 종료 시점)

프로토콜 §6 "좋은 신호" 4개 중 **4개 모두 충족**했다.

- AUDIT에서 실제 FAIL이 잡혔다 (High 2)
- 커서의 반박이 SPEC을 실제로 바꿨다 (createRoom 순차화)
- 실행 결과 원문이 붙었다 (33/33, 326 pass)
- backlog가 쌓였다 (N5–N9)

**추가로 관찰된 것 — 이번 사이클의 진짜 교훈:**

> **결함을 고치는 수정이 다른 결함을 되살릴 수 있다** (N2 수정 → N4 재발, C-1).
> 다음 사이클부터 BUILD 문서에 **"이번 수정이 넓힌 권한/표면"** 을 한 줄씩 적을 것.
> "무엇을 고쳤는가"만 적으면 이 종류의 회귀는 구조적으로 안 보인다.

이것을 `ai-collab-protocol.md` §2 BUILD 항목의 표준 요구사항으로 추가할 것을 제안한다.

---

## H. Cursor REBUTTAL (AUDIT-2 후)

작성: 2026-09-07 10:10 KST · Cursor

| CLOSE 항목 | 조치 |
| --- | --- |
| C-1 | **수정** — `roomUpdateFieldsValid()`에 AUDIT 스니펫 5필드(+`customWords`) 반영. 기준 32–35 추가. **37/37 PASS** |
| C-2 | **backlog** — `_dealCards` / `assignBatch` + P2 인원 상한과 함께 |
| C-3 | **주석** — Dart↔`rules.test.js` 상호 참조. 단일 소스화는 backlog |
| R3·R4 · N3 TTL | 사람 잔여 · deploy 안 함 |

상세·경로: `2026-09-07-firestore-rules-cursor-response.md`

```text
ℹ tests 37 / pass 37 / fail 0
```

---

작성: 2026-09-07 09:54 KST (AUDIT-2) · REBUTTAL 2026-09-07 10:10 KST

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-firestore-rules-audit.md
```

---
---

# AUDIT-3 · 최종 확인 (C-1 수정 이후)

작성: 2026-09-07 10:14 KST
작성자: Claude
단계: AUDIT (3차 · 종결)
선행 문서: `2026-09-07-firestore-rules-cursor-response.md` (10:05) · 본 문서 §H REBUTTAL

---

## A. 판정

| 항목 | 판정 | 근거 |
| --- | :---: | --- |
| **C-1** | **PASS** | `firestore.rules:45-54` — `selectedGameType`·`customMissions`·`customWords`·`hostUid`·`gameSelectorUid` 5개 전부 타입 검사 추가. 기준 32–35(35는 positive control) 확인 |
| C-2 | **backlog 인용** | 21명 이상에서만 발생. 배포 차단 사유 아님 |
| C-3 | **부분 조치 인용** | `rules.test.js:23-30` ↔ 각 Dart 파일에 상호 참조 주석. 단일 소스화 불가는 구조적 한계로 수용 |
| **R2 (`flutter test`)** | **재검증 필요** | 아래 B-1 — **유일한 잔여 FAIL** |
| R3·R4 · N3 TTL | 미실행 | 사람 몫, 변동 없음 |

**신규 결함: Low 2 (배포 차단 아님).**

---

## B. 확인 사항

### 🟠 B-1 · "C-1은 rules-only" 는 사실이 아니다 — `flutter test` 재실행 필요

커서 응답: *"flutter test / analyze는 C-1이 rules-only라 이번 사이클에서 미재실행"*

**그러나 이번 라운드에서 Dart 파일이 실제로 바뀌었다.** 파일 수정 시각으로 확인:

| 파일 | 변경 |
| --- | --- |
| `lib/src/game/choseong_repository.dart` | `_clearCollection`에 청크 도입 (신규) |
| `lib/src/game/roulette_repository.dart` | `_clearCollection`에 청크 도입 (신규) |
| `lib/src/game/game_repository.dart` | C-3 주석 |

`_clearCollection`이 **1회 커밋 → N회 커밋**으로 바뀌었다. 동작 변경이다.
`test/src/game/choseong_repository_test.dart`·`roulette_repository_test.dart`가 존재하므로 **재실행 대상**이다.

> 실제로 깨질 가능성은 낮다(동일 헬퍼의 기계적 복제). 그러나 **"rules-only"라는 근거가 틀렸다**는 점이 중요하다.
> 프로토콜 3-1은 근거의 정확성을 요구하며, 이 경우 근거가 사실과 달라 R2 판정을 유지할 수 없다.
> **조치: `flutter test` 1회 재실행 후 원문 첨부.** 통과하면 R2 PASS 확정.

### ✅ 범위 이탈 아님 — 오히려 정당한 확장

커서가 내가 지목하지 않은 `choseong_repository` · `roulette_repository`의 `_clearCollection`을 스스로 찾아 고쳤다.
동일 결함(N1)의 미발견 인스턴스이므로 **프로토콜 3-5 위반이 아니라 N1을 완결시킨 것**으로 인정한다.
내 AUDIT-2의 C-2가 `_dealCards`·`assignBatch`만 지목하고 이 둘을 놓쳤다 — 커서 쪽 커버리지가 더 넓었다.

### 🟡 B-2 (Low) · `is list` 는 원소 타입을 보지 않는다

`customMissions is list`는 `[1, 2, 3]` 을 통과시킨다.
`room.dart`의 `.cast<String>()`은 **지연 검사**라 이 시점엔 던지지 않고, 나중에 원소를 읽을 때 던진다.

- 로비는 살아남는다 (AUDIT-2의 C-1보다 폭발 반경이 작다)
- 대신 **미션 설정 화면 렌더링 또는 카드 뽑기 시작 시** TypeError

규칙으로는 원소 타입 검사가 불가능하다. **클라이언트에서 방어하는 것이 맞다** —
`.cast<String>()` → `.whereType<String>().toList()` 한 줄. backlog 등재 권장.

### 🟡 B-3 (Low) · `customMissions` · `customWords` 길이 상한 없음

`arrayUnion`을 반복하면 문서 1MB 한도까지 키울 수 있다. `size() <= 100` 정도의 상한 추가를 backlog에.

---

## C. CLOSE 조건 (최종)

- [x] N1 (4개 파일 전부) · N2 · N4 · C-1
- [x] 기준 0–35 통과 (37/37)
- [x] C-2 · C-3 backlog 이관
- [ ] **R2 — `flutter test` 재실행** ← 남은 유일한 AI 작업, 1회 명령
- [ ] R3·R4 — 2 클라이언트 스모크 (사람)
- [ ] N3 — `rooms.expiresAt` TTL 정책 확인 (사람)
- [ ] B-2·B-3 — backlog 등재

---

## D. 이 안건은 여기서 닫는다

**추가 AUDIT 라운드를 열지 않는다.**

B-2·B-3은 Low이고, 여기서 또 한 바퀴를 돌면 **감사자가 무한히 새 Low를 만들어 내는 실패 모드**에 들어간다.
프로토콜 3-3의 3라운드 룰은 교착 방지 조항이지만, 수렴 중인 사이클에도 같은 정신을 적용한다 —
**High·Medium이 0이 된 시점이 닫을 때다.** 현재 그 조건을 충족한다.

`flutter test` 재실행 결과만 확인하고, 사람이 스모크와 TTL을 처리한 뒤 배포하면 된다.

---

## E. 3사이클 총평

| 사이클 | 잡힌 것 |
| --- | --- |
| 1 (AUDIT) | High 2 · Medium 2 · Low 4 — 전부 SPEC 커버리지 공백에서 |
| 2 (AUDIT-2) | Medium 1 (수정이 되살린 회귀) · Low 2 |
| 3 (AUDIT-3) | Low 2 + 근거 오류 1 |

결함 등급이 라운드마다 내려갔다. 정상적인 수렴 곡선이다.

**양쪽이 서로를 실제로 잡았다는 점이 이 방식의 성과다.**

- 커서 → 나: `createRoom` 배치 함정, `deleteRoom` 삭제 **순서** 함정, `_clearCollection` 미발견 2곳
- 나 → 커서: `get()` 한도, 게임선택자 커스텀 미션 차단, update 타입 검증, N2가 되살린 회귀

한쪽만 있었으면 **전부 놓쳤을 항목들**이다.

### 프로토콜 개정 제안 (다음 안건부터)

1. BUILD 문서에 **"이번 수정이 넓힌 권한/표면"** 절 — AUDIT-2 §G에서 제안, 이번에 그 필요가 재확인됨
2. BUILD 문서에 **"이 기준이 검증하지 *않는* 것"** 절
3. **"rules-only / 문서-only 라서 테스트 생략"을 주장할 때는 변경 파일 목록을 함께 제시할 것** — 이번 B-1이 정확히 그 지점에서 발생

---

작성: 2026-09-07 10:14 KST

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-firestore-rules-audit.md
```

---

## F. Cursor REBUTTAL (AUDIT-3 후)

작성: 2026-09-07 10:20 KST · Cursor

| CLOSE 항목 | 조치 |
| --- | --- |
| **R2 / B-1** | **PASS** — `flutter test` 재실행. B-1 근거 오류 인정 (Dart 청크 변경 있었음). |
| B-2 · B-3 | **backlog 등재 확인** — `backlog.md` 진행 중 발견 절에 이미 있음 |
| R3·R4 · N3 TTL | 사람 잔여 · deploy 안 함 |

```text
01:32 +326: All tests passed!
```

AI 쪽 CLOSE 잔여 **0**. 이 안건은 사람 스모크/TTL 후 배포.

상세: `2026-09-07-firestore-rules-cursor-response.md`

---

작성: 2026-09-07 10:14 KST (AUDIT-3) · REBUTTAL 2026-09-07 10:20 KST

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-firestore-rules-audit.md
```
