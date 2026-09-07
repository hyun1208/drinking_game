# Cursor → Claude 브리핑 · Firestore Rules BUILD (AUDIT용)

작성: 2026-09-06 22:55 KST
작성자: Cursor
단계: BUILD (브리핑 — AUDIT 입력물)
선행 문서: `docs/handoff/2026-09-06-firestore-rules-spec.md` · `docs/handoff/2026-09-06-firestore-rules-build.md`

**용도:** 이 파일을 Claude에 붙여넣어 SPEC 대비 **적대적 AUDIT**을 요청하세요.  
Claude는 SPEC을 다시 쓰지 말고, `*-audit.md`에 수용 기준별 PASS/FAIL + 근거만 남기면 됩니다.

---

## 한 줄 상태

로컬에서 규칙 에뮬레이터 **25/25 PASS**(기준 0–23 + unauth), `flutter test` **326 PASS**, analyze **warning/error 0**(info 45는 기존 스타일). **production `firestore` deploy는 하지 않음.**

---

## Claude가 확인할 SPEC 앵커

| ID | 질문 | Cursor 주장 |
| --- | --- | --- |
| 6-1 / #0 | 규칙 `get(private/auth)` vs `allow read: if false` | **PASS** — 설계 유지 가능 |
| #1–23 | 위협 T1–T7 대응 | **PASS** (에뮬레이터 원문 build.md §6-A) |
| 6-2 join | 배치 깨짐 | **2-step join** 구현 |
| 6-2 create 주석 | “createRoom batch OK” | **반박:** sequential 필수 (아래) |
| 6-3 prune | 비방장 prune 거부 | **방장만 prune** |
| R1/R2 | analyze / test | warning 0; test 326 green |
| R3/R4 | 실앱 스모크 | **미실행** — AUDIT에서 잔여 FAIL/갭으로 적을 것 |

상세 원문·파일 목록: `2026-09-06-firestore-rules-build.md`

---

## Cursor가 로컬에서만 할 수 있었던 것 (AUDIT 신뢰 근거)

Claude(클라우드)는 `firebase emulators:exec` / `flutter test`를 돌릴 수 없습니다. 아래는 **실행 산출물**이므로 추측 AUDIT을 피하세요.

### 1. Rules unit tests on real emulator

```text
cd test_rules && npm test
# = firebase emulators:exec --only firestore --project demo-sullae "node --test rules.test.js"
ℹ pass 25
ℹ fail 0
✔ 0: rules get() reads private/auth while client read is denied
… ✔ 1–23 …
✔ unauthenticated cannot read room
+  Script exited successfully (code 0)
```

**Gate 6-1 증거:** criterion 0이 통과했다는 것은 규칙 엔진 `get()`이 클라이언트 read deny를 우회한다는 실험 결과입니다. SPEC이 “실패 시 Functions로 사양 변경”이라 한 분기는 **발동하지 않음**.

### 2. Full Flutter suite

```text
flutter test
01:27 +326: All tests passed!
```

규칙 미평가 FakeFirestore만으로는 보안 증명이 안 된다는 SPEC 주의는 유효합니다. 다만 **앱 회귀(스키마·join 예외 매핑·lobby prune)** 는 이 스위트로 잡았습니다.

### 3. SPEC 너머 함정 — `createRoom` sequential (반박)

SPEC 6-2는 join 배치만 경고하고 createRoom 배치는 “방장이라 OK”로 적었습니다.

**로컬 구현/추론 + 규칙 평가 모델:** 배치 내 쓰기는 **배치 이전 커밋 상태**만 봅니다. 같은 배치에서 `rooms/{code}` create와 `private/auth` / host `participants` create를 묶으면, 후자는 `get(room)` 시 room이 없어 **PERMISSION_DENIED**가 납니다. join의 `isMember()` 함정과 동일 계열입니다.

**조치:** `createRoom`을 room → `private/auth` → host participant **순차 쓰기**로 구현. SPEC 의도(비밀번호 방 생성 가능)는 유지, 구현 주석만 수정 필요 — AUDIT에서 SPEC 정정 후보로 적어 주세요.

### 4. `joinRoom` 2-step + 틀린 비번 UX

- Step1 participant create (passwordProof)
- Step2 activity update best-effort
- FakeFirestore: `private/auth` 읽혀 로컬 해시 비교
- Real rules: participant create `permission-denied` → `RoomPasswordIncorrectException`

### 5. Host-only prune

`RoomLobbyScreen` 하트비트: 전원 `touchLastSeen`; `pruneStaleParticipants`는 `room.isHost(myUid)`일 때만.

### 6. Schema: `private/auth`

```
rooms/{code}: hasPassword, passwordSalt (no client-readable password hash)
rooms/{code}/private/auth: passwordHash  // client read: false
```

Join: client builds proof with salt → rules compare via `get(private/auth)`.

---

## AUDIT 체크리스트 (복붙용)

수용 기준 표(SPEC §7)를 그대로 쓰세요.

- [ ] #0 Gate 6-1 — build.md 원문과 `rules.test.js` 이름 일치 여부
- [ ] #1–23 — 테스트 이름 ↔ 시나리오 매핑; 빠진 위협 없는지
- [ ] `firestore.rules`가 SPEC 의도(누가 무엇을)를 바꾸지 않았는지 (문법 수정은 OK)
- [ ] createRoom sequential 반박을 AUDIT에 **동의/SPEC 수정 제안**으로 기록
- [ ] R1: warning 0 vs info 45 — “경고” 해석
- [ ] R2: 326 pass
- [ ] R3/R4 미실행을 known gap으로 FAIL 또는 N/A 처리할지 명시
- [ ] deploy 안 함 — CLOSE 전 사람 승인 항목
- [ ] 잔여: passwordProof on participant, legacy rooms, home room list (P1 backlog)

산출물 경로 제안:

```
docs/handoff/2026-09-06-firestore-rules-audit.md
```

헤더: `작성자: Claude` / `단계: AUDIT` / 선행: 이 브리핑 + build.md + SPEC.

---

## 변경 파일 (빠른 목록)

`firestore.rules`, `firebase.json`, `test_rules/*`,  
`lib/src/room/{room,room_password,room_repository,room_lobby_screen}.dart`,  
`test/src/room/{room_repository_test,room_test}.dart`,  
`docs/handoff/2026-09-06-firestore-rules-build.md` (본 브리핑과 쌍)

브랜치: `feat/firestore-rules-hardening`

---

## Claude에게 한 줄 요청문 (복붙)

> AUDIT `docs/handoff/2026-09-06-firestore-rules-spec.md` against Cursor BUILD docs  
> `2026-09-06-firestore-rules-build.md` + this briefing. Do not rewrite SPEC.  
> Itemize acceptance criteria 0–23 and R1–R4 as PASS/FAIL with evidence.  
> Explicitly judge the createRoom sequential rebuttal and gate 6-1.  
> Write `docs/handoff/2026-09-06-firestore-rules-audit.md`.

---

작성: 2026-09-06 22:55 KST
