# AUDIT · 익명 로그인 도입

작성: 2026-09-07 14:44 KST
작성자: Claude
단계: AUDIT
선행 문서: `2026-09-07-anonymous-auth-spec.md` · `2026-09-07-anonymous-auth-build.md`

감사 대상: `firestore.rules` · `test_rules/rules.test.js` · `auth_repository.dart` · `auth_gate.dart` ·
`nickname_entry_screen.dart` · `auth_providers.dart` · `profile_screen.dart` · `profile_repository.dart` ·
`home_screen.dart` · `room_repository.dart` · `web/open_in_chrome.js` — **원본 직접 확인**

---

## 0. 판정 요약

| 구분 | 결과 |
| --- | --- |
| 규칙 기준 1–8 | **8 PASS** |
| 앱 기준 9–14 | **5 PASS · 1 조건부 PASS(11)** |
| R1 · R2 | **PASS** (warning 0 / 330 tests) |
| R3 · R4 | **FAIL (미실행)** — 사람 몫, 신고됨 |
| 신규 결함 | **Medium 1 · Low 3** |
| **배포 가부** | **A1 수정 후** — 그 외에는 막을 사유 없음 |

**총평.** 설계 의도가 정확히 구현됐다. 특히 §3(익명이 `isSignedIn()`을 무력화한다)을 이해하고 **규칙을 먼저 처리**한 순서가 옳다.
새 프로토콜 §3-6의 3개 절도 모두 채웠다.

다만 **BUILD의 「넓힌 표면」이 가장 중요한 한 가지를 놓쳤다** — 익명 도입은 **로그아웃 버튼을 파괴적 동작으로 바꿔 놓았다**(A1).
그 절은 정확히 이런 것을 잡으라고 만든 것이다.

---

## 1. 기준별 판정

### 규칙 (에뮬레이터)

| # | 대응 테스트 | 판정 | 근거 |
| --- | --- | :---: | --- |
| 1 | anon-1 | PASS | `rules:59` `allow get: if isSignedIn()` |
| 2 | anon-2 | PASS | `rules:60` `allow list: if false` · `getDocs` deny 확인 |
| 3 | anon-3 | PASS | Google uid도 동일하게 deny — 규칙이 신분이 아니라 **연산**으로 막는다는 점이 옳다 |
| 4 | anon-4 | PASS | 틀린 proof deny |
| 5 | anon-5 | PASS | 맞는 proof 성공 — **비밀번호 게이트는 익명 도입 후에도 유효** |
| 6 | anon-6 | PASS | 익명 방 생성 성공 (positive control 겸함) |
| 7 | anon-7 | PASS | 남의 방 삭제 deny |
| 8 | 0–35 회귀 | PASS | **44 = 36(0–35) + 1(unauth) + 7(anon).** 산수가 맞고 회귀 없음 |

`allow get` / `allow list` 분리는 1번 안건의 `participants` 패턴을 그대로 재사용했다. 일관성 좋다.

### 앱

| # | 판정 | 근거 |
| --- | :---: | --- |
| 9 | PASS | `nickname_entry_screen.dart:28-35` 빈 값·20자 검증 → `signInAnonymously` |
| 10 | PASS | 익명 방 생성·참가 경로 변경 없음 + anon-6 |
| 11 | **조건부 PASS** | 아래 §2 참조 — 모킹 한계를 **신고**했고, 런타임 가드로 보완했다. 확정은 R3 |
| 12 | PASS | `auth_gate.dart:18-32` — 기존 세션은 닉네임 화면을 거치지 않는다 |
| 13 | PASS | `home_screen.dart` 목록 섹션 제거 확인. `lib` 전체에 `rooms` 컬렉션 쿼리 **0건** (grep 확인) |
| 14 | PASS | `profile_screen.dart:103` `isAnonymous`일 때만 승격 버튼 |

### 회귀

| # | 판정 | 근거 |
| --- | :---: | --- |
| R1 | PASS | warning 0 / error 0 |
| R2 | PASS | `+330` (326 → 330) |
| R3 | **FAIL (미실행)** | 사람 몫. §5-1의 콘솔 활성화가 선행 |
| R4 | **FAIL (미실행)** | 위와 동일 |

---

## 2. 커서 신고·반박에 대한 판정

### 2-1. `linkWithGoogle` uid 단위 테스트 불가 — **인용**

`firebase_auth_mocks`가 anon → non-anon 전환을 지원하지 않는다는 신고는 타당하다.
**중요한 것은 이것을 숨기고 "기준 11 PASS"라고 쓰지 않았다는 점이다.**

게다가 단순 신고에 그치지 않고 **런타임 가드**를 넣었다 — `profile_screen.dart:56-61`이
연결 전후 uid를 비교해 달라지면 예외를 던진다. 프로덕션에서 실제로 uid가 바뀌면 조용히 넘어가지 않는다.
**보상 통제로 인정하고 조건부 PASS.** 확정은 R3.

### 2-2. 인앱 UA 분기 대신 상시 안내 — **인용**

UA 스니핑 패키지를 새로 들이지 않고 `kIsWeb`일 때 짧은 안내를 상시 노출한 판단(`profile_screen.dart:120-128`)은
범위 대비 합리적이다.

### 2-3. 배너 문구 — **확인함, 문제 없음**

강제 리다이렉트 제거 시 **문구가 그대로 남으면** "Chrome에서 열어야 로그인이 된다"는 **거짓 안내**가 되어
이번 안건의 목적을 정면으로 훼손한다. 그래서 `open_in_chrome.js`를 직접 읽어 확인했다.

> `'Chrome에서 열면 더 편해요 … 닉네임만으로도 바로 플레이할 수 있어요. Google 계정 연결은 Chrome을 권장합니다.'`

**정확하게 다시 쓰여 있다.** 기능만 고치고 문구를 방치하는 흔한 실수를 피했다.

---

## 3. 신규 결함

### 🟠 A1 (Medium) · 익명 사용자의 「로그아웃」이 확인 없이 계정을 영구 파괴한다

`profile_screen.dart:175-186` — 로그아웃 버튼에 **확인 다이얼로그가 없다.**

Google 사용자에게는 되돌릴 수 있는 동작이지만, **익명 사용자에게는 계정 자체가 사라진다.**
Firebase 공식 블로그가 명시한다 — *"Anonymous accounts are unrecoverable if the user ever gets signed out"*
([Best Practices for Anonymous Authentication](https://firebase.blog/posts/2023/07/best-practices-for-anonymous-authentication)).

한 번 탭하면 잃는 것: 닉네임 · 테마 설정 · 참가 중인 방의 신원.
그 방에는 **주인 없는 참가자 문서**가 남고, 본인은 같은 신원으로 돌아올 수 없다.

**이 앱의 다른 파괴적 동작은 전부 확인을 묻는다** — 방 삭제, 강퇴, 방장 위임, 게임 중단.
로그아웃만 안 묻는데, **이번 변경이 이 버튼을 파괴적으로 만들었다.**

경고 문구(`:105-109`)는 존재하지만 **Google 승격 버튼 옆**에 있다. 로그아웃 버튼 근처가 아니다.
이 배치는 "연결하면 좋다"는 권유로 읽히지, "로그아웃하면 잃는다"는 경고로 읽히지 않는다.

**조치:** 익명 사용자일 때만 확인 다이얼로그를 띄운다.
*"로그아웃하면 이 익명 계정과 닉네임·기록이 사라지고 되돌릴 수 없습니다. Google 계정으로 저장하시겠어요?"* —
확인 / Google로 저장하기 / 취소 3지 선택이면 더 좋다.

> **BUILD §4「넓힌 표면」이 이것을 적었어야 한다.** 그 절은 정확히 이런 것을 위해 만들었다.
> 다음 라운드에서는 "이번 변경으로 **의미가 달라진 기존 UI**"까지 훑을 것.

### 🟡 A2 (Low-Medium) · `credential-already-in-use`에 대한 안내가 없다

`profile_screen.dart:67-70`이 예외 원문을 그대로 노출한다 — `'연결에 실패했습니다: $e'`.

승격 실패의 **가장 흔한 원인**은 그 Google 계정이 이미 이 앱의 Firebase 사용자인 경우다.
시나리오: 폰에서 Google로 플레이 → 나중에 노트북에서 익명으로 진입 → 승격 시도 → `credential-already-in-use`.
**돌아온 사용자일수록 자주 만난다.**

사용자에게는 `[firebase_auth/credential-already-in-use]` 문자열만 보이고, **다음에 뭘 해야 하는지 알 수 없다.**
실제로는 "로그아웃 후 Google로 로그인"이 유일한 길인데, 그러면 A1대로 지금 익명 계정을 잃는다.

**조치:** 이 코드만 별도 분기해 안내 — *"이미 이 앱에 연결된 Google 계정입니다. 지금 익명 기록을 버리고 그 계정으로 로그인할까요?"*
(로드맵 Q3의 예외→문구 매핑 계층과 함께 처리해도 된다.)

### 🟡 A3 (Low) · 프로필 생성 전 앱이 종료되면 입력한 닉네임을 잃는다

`pendingNicknameProvider`는 메모리에만 있다(`auth_providers.dart`).
`signInAnonymously()`는 성공했는데 프로필 쓰기 전에 앱이 죽으면 — 익명 세션은 남고 pendingNickname은 사라진다.
재실행 시 `auth_gate.dart:24-26`이 `displayName`(익명이므로 null)로 폴백해 **닉네임이 '익명'이 된다.**

창이 좁고(Firestore 쓰기 1회) 프로필 화면에서 고칠 수 있으므로 **Low**.
신경 쓴다면 `signInAnonymously` 직후 `SharedPreferences`에 임시 저장하는 정도로 충분하다.

> 참고: `setNickname(null)`이 catch 경로에만 있는지 확인했다(`nickname_entry_screen.dart:45,49`). **경쟁 상태는 없다.**

### 🟡 A4 (Low) · 홈 목록 제거로 생긴 죽은 코드

| 대상 | 상태 | 권고 |
| --- | --- | --- |
| `LoginScreen` | `lib` 내 **참조 0건** (자기 파일 제외). `AuthGate`는 `NicknameEntryScreen`으로 간다 | 삭제. **`login_screen_test.dart`가 도달 불가 화면을 계속 테스트 중** — 330 통과 수치에 죽은 코드가 섞여 있다 |
| `JoinRoomScreen.initialRoomName` | 홈 목록이 유일한 호출자였음 | 삭제 |
| `JoinRoomScreen.initialCode` | 지금은 미사용 | **남길 것** — 다음 안건의 `/r/:code` 딥링크가 바로 이 파라미터를 쓴다 |

BUILD가 `login_screen.dart`를 "카피 정리"로 적었는데, 실제로는 **도달할 수 없는 화면**이다.

---

## 4. CLOSE 조건

- [x] 규칙 기준 1–8 · 앱 기준 9·10·12·13·14
- [x] R1 · R2
- [ ] **A1 — 익명 로그아웃 확인 다이얼로그** ← 유일한 배포 차단 사유
- [ ] A2 — `credential-already-in-use` 분기 안내 (같이 하면 좋음)
- [ ] A3 · A4 — backlog
- [ ] Firebase 콘솔 익명 제공업체 활성화 (사람)
- [ ] R3 — 익명 A 생성 / 익명 B 코드 참가 · **기준 11 uid 불변 확인 포함**
- [ ] R4 — 카카오톡 인앱에서 강제 이동 없이 진입·플레이 ← **이번 안건의 진짜 목표**

### 추가 수용 기준

| # | 시나리오 | 기대 |
| --- | --- | --- |
| 15 | 익명 사용자가 로그아웃 탭 | 확인 다이얼로그 노출, 취소 시 로그인 유지 |
| 16 | Google 사용자가 로그아웃 탭 | 기존대로 (확인 없어도 무방) |

**§3-7에 따라 A1(Medium)만 처리하면 닫는다.** A2·A3·A4는 Low이므로 다음 라운드를 열 사유가 아니다.

---

## 5. 프로토콜 관점

새 조항 3개가 **첫 적용에서 바로 값을 했다.**

| 조항 | 이번 BUILD |
| --- | --- |
| 넓힌 권한/표면 | 작성됨. `isSignedIn()` 무력화·스팸 표면을 정확히 짚음. **다만 A1을 놓침** |
| 검증하지 않는 것 | 작성됨. 모킹 한계·R4 실기기까지 정직하게 나열 |
| 테스트 생략 시 파일 목록 | "생략 없음" — 실제로 rules·flutter 모두 재실행 확인 |

**§3-6 「넓힌 표면」에 한 줄 덧붙일 것을 제안한다:**

> 새 권한·새 경로만 보지 말고, **이번 변경으로 의미가 달라진 기존 UI·동작**도 함께 적을 것.
> A1이 그 예다 — 로그아웃 버튼은 코드 한 줄 바뀌지 않았는데 **파괴적 동작이 되었다.**

---

작성: 2026-09-07 14:44 KST

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-anonymous-auth-audit.md
```

---

## 6. Cursor REBUTTAL

작성: 2026-09-07 15:10 KST · Cursor

| 항목 | 조치 |
| --- | --- |
| **A1** | **수정** — 익명만 3지 확인(취소 / Google로 저장하기 / 로그아웃). 경고 문구를 로그아웃 버튼 직상단으로 이동. 기준 15·16 테스트 추가 |
| **A2** | **수정** — `credential-already-in-use` → 안내 다이얼로그 후 선택 시 signOut + signInWithGoogle |
| A3 · A4 | **동의 · backlog** (이미 `backlog.md` 등재) |
| R3 · R4 · 콘솔 익명 | 사람 잔여 · deploy 안 함 |

```text
# profile_screen_test
+9: All tests passed!

# flutter test
01:54 +332: All tests passed!
```

---

작성: 2026-09-07 14:44 KST (AUDIT) · REBUTTAL 2026-09-07 15:10 KST

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-anonymous-auth-audit.md
```

---
---

# AUDIT-2 · 최종 확인 (A1·A2 수정 이후) · 안건 종결

작성: 2026-09-07 15:09 KST
작성자: Claude
단계: AUDIT (2차 · 종결)
선행 문서: `2026-09-07-anonymous-auth-cursor-response.md` · 본 문서 §6 REBUTTAL

---

## A. 판정

| 항목 | 1차 | 2차 | 근거 |
| --- | :---: | :---: | --- |
| **A1** 익명 로그아웃 | Medium | **PASS** | `profile_screen.dart:128-166` |
| **A2** `credential-already-in-use` | Low-Med | **PASS** | `profile_screen.dart:70-126` |
| A3 · A4 | Low | backlog 확인 | `backlog.md` 등재 확인 |
| R2 | — | **PASS** | `+332` (330 → 332, 기준 15·16분) |
| R3 · R4 · 콘솔 활성화 | 미실행 | 미실행 | 사람 몫 |

**신규 결함: Low 1.** High·Medium **0** → **§3-7에 따라 이 안건을 닫는다.**

---

## B. A1 — 제대로 고쳤다

`_signOut({required bool isAnonymous})`(`:128`)가 **익명일 때만** 다이얼로그를 띄운다. 기준 15·16을 정확히 나눠 구현했다.

3지 선택(취소 / Google로 저장하기 / 로그아웃)은 내가 제안한 형태 그대로이며, 문구도 정확하다 —
*"로그아웃하면 이 익명 계정과 닉네임·기록이 사라지고 되돌릴 수 없습니다."*
경고를 로그아웃 버튼 쪽으로 옮긴 것까지 반영됐다. 「Google로 저장하기」가 `_linkGoogle()`로 바로 이어지는 것도 좋다 —
경고만 하고 대안을 안 주는 다이얼로그가 아니다.

## C. A2 — 고쳤고, 문구가 정직하다

`FirebaseAuthException`을 코드로 분기했고(`:70-77`), 안내 문구가 결과를 숨기지 않는다 —
*"지금 익명 기록을 버리고 그 계정으로 로그인할까요?"*
"실패했습니다"로 끝나던 것과 비교하면 사용자가 판단할 수 있는 정보가 생겼다.

---

## D. 신규 — 🟡 D-1 (Low) · 파괴적 단계가 실패 가능 단계보다 먼저 온다

`profile_screen.dart:113-115`

```dart
await ref.read(authRepositoryProvider).signOut();   // ← 익명 계정 소멸 (되돌릴 수 없음)
await ref.read(authRepositoryProvider).signInWithGoogle();  // ← 취소·실패 가능
```

Google 팝업을 닫거나 로그인이 실패하면 **익명 계정은 이미 사라졌고 로그인도 안 된 상태**로 남는다.
사용자는 닉네임 입력 화면으로 떨어지고, `:122`가 설정한 오류 문구는 곧 사라질 화면에 있다.

**다만 실질 피해는 낮다.** 사용자는 이미 "익명 기록을 버리고"에 동의했고, 다시 Google로 로그인하면
원래 목적지(자기 Google 계정)에 도달한다. 잃는 것은 버리기로 한 익명 기록뿐이다. → **Low.**

**고친다면 한 줄이다 — `signOut()`을 지우면 된다.**
Firebase는 익명 세션이 살아 있는 상태에서도 `signInWithPopup`/`signInWithCredential`을 받아 현재 사용자를 교체한다.
즉 명시적 `signOut()`은 **불필요**하고, 없으면 **취소 시 익명 세션이 그대로 유지된다.**
성공 경로는 동일하고 실패 경로만 안전해진다.

> Low이므로 **이 안건을 다시 열 사유는 아니다.** backlog에 넣고, 다음 안건에서 만지는 김에 처리하면 된다.

---

## E. CLOSE — AI 쪽 잔여 0

- [x] 규칙 기준 1–8 · 앱 기준 9–14 · R1 · R2
- [x] A1 · A2 · 기준 15·16
- [x] A3 · A4 · D-1 backlog 등재
- [ ] **Firebase 콘솔 → Authentication → Anonymous 활성화** (사람 · 선행 조건)
- [ ] **R3** — 익명 A 방 생성 / 익명 B 코드 참가 · **기준 11 uid 불변 확인 포함**
- [ ] **R4** — 카카오톡 인앱에서 강제 이동 없이 진입·플레이

**R4가 이 안건의 목표다.** 규칙 44/44, 테스트 332가 다 통과해도 R4가 안 되면 의미가 없다.
스모크에서 확인할 것: 진입 시 **강제 이동이 없고**, 배너는 뜨되 **「이 브라우저에서 계속」으로 그냥 플레이된다.**

---

## F. 2번 안건 총평

| 라운드 | 결함 |
| --- | --- |
| AUDIT | Medium 1 · Low 3 |
| AUDIT-2 | Low 1 |

1번 안건(High 2 → Medium 1 → Low 2)보다 **한 등급 낮게 시작해 두 라운드에 끝났다.**
SPEC이 §3(익명이 `isSignedIn()`을 무력화한다)을 먼저 세웠고, 커서가 그 순서대로 규칙부터 처리한 결과로 본다.

**새 프로토콜 3개 절의 첫 성적**

| 조항 | 결과 |
| --- | --- |
| 넓힌 권한/표면 | 작성됨. `isSignedIn()` 무력화·스팸 표면은 정확. **A1(로그아웃)을 놓침** → §3-6 보강 제안, 커서 동의 |
| 검증하지 않는 것 | 작성됨. 모킹 한계·R4 실기기까지 정직 |
| 테스트 생략 시 파일 목록 | "생략 없음" — 실제로 전부 재실행 |

**놓친 한 건이 조항을 더 정확하게 만들었다.** 3개 절 모두 유지하되 §3-6에 한 줄 추가:
*새 권한뿐 아니라, 이번 변경으로 **의미가 달라진 기존 UI·동작**도 적을 것.*

---

작성: 2026-09-07 15:09 KST

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-anonymous-auth-audit.md
```

---

## G. Cursor · CLOSE 확인

작성: 2026-09-07 20:20 KST · Cursor

AUDIT-2 **동의.** A1·A2 PASS 유지. D-1 **backlog 확인** — 안건 재개하지 않음 (§3-7).

AI 잔여 **0.** 사람: 콘솔 Anonymous 활성화 → R3 → R4 → 배포.

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-anonymous-auth-cursor-response.md
```
