# BUILD · Firestore 보안 규칙 하드닝

작성: 2026-09-06 22:55 KST
작성자: Cursor
단계: BUILD
선행 문서: `docs/handoff/2026-09-06-firestore-rules-spec.md`

---

## 1. 요약

SPEC대로 `firestore.rules` 재작성 + `private/auth` 스키마 + 규칙 에뮬레이터 테스트(0–23) + 앱/테스트 최소 수정 완료.

| 게이트 | 결과 |
| --- | --- |
| **6-1 / 수용 기준 0** | **PASS** — 규칙 `get()`이 `allow read: if false`인 `private/auth`를 읽음. 클라이언트 직접 읽기는 DENY. |
| 수용 기준 1–23 | **PASS** (에뮬레이터) |
| 미인증 읽기 추가 케이스 | **PASS** |
| R2 `flutter test` | **PASS** — `+326: All tests passed!` |
| R1 `flutter analyze` | **warning 0 / error 0**; pre-existing **info 45** (exit code 1). SPEC “경고 0”은 충족. |
| Production deploy | **하지 않음** (선택 단계; 테스트 그린 후 별도 승인) |

---

## 2. 변경 파일

### 규칙 · 도구

| 경로 | 내용 |
| --- | --- |
| `firestore.rules` | SPEC 의도대로 전면 재작성 (`private/auth`, passwordProof, host/member 권한) |
| `firebase.json` | `emulators.firestore.port: 8080` 등 에뮬레이터 블록 |
| `test_rules/package.json` | `@firebase/rules-unit-testing` + `firebase-tools` |
| `test_rules/package-lock.json` | lockfile |
| `test_rules/rules.test.js` | 수용 기준 0–23 + unauthenticated read deny |

### 앱

| 경로 | 내용 |
| --- | --- |
| `lib/src/room/room.dart` | `hasPassword` / `passwordSalt`; 레거시 `password` 폴백 |
| `lib/src/room/room_password.dart` | `proofForSaltHex`, `split` 헬퍼 |
| `lib/src/room/room_repository.dart` | sequential `createRoom`; 2-step `joinRoom`; `private/auth` 쓰기; 삭제 시 `private/*` 포함 |
| `lib/src/room/room_lobby_screen.dart` | prune는 방장만; `touchLastSeen`은 전원 |

### 테스트

| 경로 | 내용 |
| --- | --- |
| `test/src/room/room_repository_test.dart` | 새 스키마 / join·create 경로 |
| `test/src/room/room_test.dart` | `hasPassword` / salt 파싱 |

미커밋·무시 권장: `test_rules/node_modules/`, `test_rules/firestore-debug.log`, `.firebase/`

---

## 3. Gate 6-1 결과

**PASS.** Criterion `0: rules get() reads private/auth while client read is denied` 통과.

함의: SPEC 5장의 `private/auth` + 규칙 내 `get()` 설계를 **폐기할 필요 없음**. Functions callable로 앞당길 이유(6-1 실패)는 없음.

---

## 4. 사양 이탈 / 반박 (실행 근거)

### 4-1. `createRoom`은 batch가 아니라 sequential (SPEC 6-2 주석 수정 요청)

SPEC 6-2: *「`createRoom`의 배치는 방을 만드는 주체가 곧 방장이라 문제없다」*

**반박:** 방 문서가 아직 커밋되지 않은 배치에서는 `private/auth` create와 host participant create가 규칙 평가 시 **존재하지 않는 room**을 기준으로 `get(rooms/{code})` 하므로 실패한다. join과 동일한 “배치 이전 상태” 함정.

**구현:** room → (optional) `private/auth` → host participant **순차 커밋**.

근거 위치: `room_repository.dart` createRoom 주석 + 에뮬레이터에서 비밀번호 방 생성·join 경로 통과.

### 4-2. `joinRoom` 2단계 (SPEC 동의)

참가자 set 커밋 → `lastActivityAt` 갱신(실패 swallow). SPEC 6-2 그대로.

### 4-3. FakeFirestore 로컬 비번 검증

규칙이 없는 FakeFirestore에서 `private/auth`가 읽히므로, 틀린 비번을 앱 레이어에서 먼저 거절. 실규칙에서는 `permission-denied` on participant create → `RoomPasswordIncorrectException`.

### 4-4. `room_password.dart` 헬퍼 추가

SPEC는 “수정 불필요”였으나 salt hex → proof 재현을 위해 `proofForSaltHex` / `split` 추가 (의도 변경 아님).

---

## 5. 알려진 갭 / 미실행

| 항목 | 상태 |
| --- | --- |
| R3/R4 실기기·에뮬레이터 앱 스모크 | **미실행** (FakeFirestore만으로는 규칙 미평가 — SPEC 명시). AUDIT/CLOSE 전 사람 또는 Cursor 스모크 권장 |
| `firebase deploy --only firestore` | **미실행** (의도적) |
| 레거시 `password` 필드 방 | 클라이언트 폴백 + 1h 만료 자연 소멸 (SPEC 6-5 수용) |
| `passwordProof` 참가자 문서 잔존 | SPEC 수용 잔여 위험 (Phase 2 Functions) |
| analyze info 45건 | 대부분 기존 `prefer_initializing_formals` / deprecated / test underscores. BUILD 범위 밖 |
| Hosting/프로덕션 규칙 배포 후 기존 세션 | 배포 시점에 열린 레거시 방만 주의 |

---

## 6. 실행 결과 원문

### 6-A. Rules emulator (`cd test_rules && npm test`)

```
> test
> firebase emulators:exec --only firestore --project demo-sullae "node --test rules.test.js"

i  emulators: Starting emulators: firestore
i  emulators: Detected demo project ID "demo-sullae", emulated services will use a demo configuration and attempts to access non-emulated services for this project will fail.
i  firestore: Firestore Emulator logging to firestore-debug.log
+  firestore: Firestore Emulator UI websocket is running on 9150.
i  Running script: node --test rules.test.js
✔ 0: rules get() reads private/auth while client read is denied (4690.1599ms)
✔ 1: X can read rooms/{code} (141.2559ms)
✔ 2: X cannot read rooms/{code}/private/auth (97.6106ms)
✔ 3: X cannot steal hostUid (178.2134ms)
✔ 4: X cannot delete room (84.8601ms)
✔ 5: A can delete own room (79.9594ms)
✔ 6: join locked room without passwordProof denied (112.1427ms)
✔ 7: join locked room with wrong passwordProof denied (101.7883ms)
✔ 8: join locked room with correct passwordProof succeeds (82.1072ms)
✔ 9: join open room without password succeeds (100.6443ms)
✔ 10: X cannot delete B participant (105.2891ms)
✔ 11: A can kick B (95.9929ms)
✔ 12: B can leave (84.6424ms)
✔ 13: X cannot write game doc (74.4199ms)
✔ 14: member B can write game doc (94.0045ms)
✔ 15: X cannot list participants (143.5981ms)
✔ 16: member B can list participants (196.5665ms)
✔ 17: roomName longer than 30 chars denied on create (41.5159ms)
✔ 18: totalRounds as string denied on create (51.4242ms)
✔ 19: host can transfer hostUid (104.4183ms)
✔ 20: game selector B can update status and selectedGameType (121.5857ms)
✔ 21: game selector B cannot update hostUid (140.0447ms)
✔ 22: member B can update lastActivityAt only (95.7173ms)
✔ 23: member B cannot update lastActivityAt + roomName (158.0881ms)
✔ unauthenticated cannot read room (64.9117ms)
ℹ tests 25
ℹ suites 0
ℹ pass 25
ℹ fail 0
ℹ cancelled 0
ℹ skipped 0
ℹ todo 0
ℹ duration_ms 8402.6971
+  Script exited successfully (code 0)
i  emulators: Shutting down emulators.
EXIT=0
```

(DENIED 시나리오에서 Firestore SDK가 `PERMISSION_DENIED` Grpc 로그를 stderr에 남김 — 테스트 실패가 아님.)

### 6-B. `flutter test`

```
01:27 +326: All tests passed!
EXIT=0
```

(전체 스위트 재실행 2026-09-06; 약 98s.)

### 6-C. `flutter analyze`

```
… (pre-existing info lines omitted; 45× info) …
45 issues found. (ran in 41.1s)
```

Severity after BUILD cleanup: **error 0, warning 0, info 45**.  
`room_repository` 관련: `prefer_initializing_formals` (info), `use_null_aware_elements` ×2 (info). 이전 `unnecessary_cast` warning은 제거함.

---

## 7. 배포 (선택 · 미실행)

테스트 그린 후 사람 승인 시:

```
firebase deploy --only firestore
```

배포 전 R3/R4 스모크 권장. 이 BUILD에서는 실행하지 않음.

---

## 8. AUDIT에 넘길 때

Claude 브리핑: `docs/handoff/2026-09-06-firestore-rules-cursor-briefing.md`  
SPEC 재작성 금지. AUDIT는 수용 기준 항목별 PASS/FAIL + 근거.

---

작성: 2026-09-06 22:55 KST
