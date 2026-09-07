# SPEC · 익명 로그인 도입

작성: 2026-09-07 10:25 KST
작성자: Claude
단계: SPEC
선행 문서: `2026-09-06-improvement-roadmap.md` (Phase 1-①) · `2026-09-07-firestore-rules-audit.md`

---

## 0. 사람 확인이 필요한 결정 하나

**홈 화면의 「테이블 위의 방」 전체 목록을 제거한다** — 이 SPEC의 보안 설계가 여기에 의존한다(§3·§4-3).
로드맵 P1이 이미 "모르는 사람 난입" 문제로 지목했고, 다음 안건(딥링크·QR)이 그 자리를 대신할 예정이라 방향은 일치한다.
**다르게 가고 싶으면 BUILD 시작 전에 알려줄 것.** 별말 없으면 이대로 진행한다.

---

## 1. 목표

술자리에서 **링크를 받은 사람이 Google 로그인 없이 닉네임만 입력하고 3초 안에 대기실에 들어오게 한다.**

부수 효과로 카카오톡 인앱 브라우저 문제가 사라진다 —
현재 `open_in_chrome.js`가 매 진입마다 Chrome으로 강제 리다이렉트하는 이유는 **Google 로그인 팝업이 인앱 브라우저에서 막히기 때문**이다.
첫 진입에 팝업이 없으면 그 우회 자체가 불필요해진다.

---

## 2. 범위

### 포함

- 익명 로그인(`signInAnonymously`) + 닉네임 입력 진입 화면
- Google 로그인을 **선택적 승격**으로 재배치 (`linkWithCredential`, uid 유지)
- 익명 도입으로 무너지는 규칙 전제 보강 (§4-2) — **이 SPEC의 절반은 보안 작업이다**
- 홈 방 목록 제거 (§4-3)
- `open_in_chrome.js` 강제 리다이렉트 → 배너로 완화
- 규칙 테스트 + 앱 테스트

### 제외 (backlog)

- go_router · 딥링크 · QR (다음 안건)
- App Check (§3에서 언급하되 이번엔 도입 안 함)
- 커스텀 도메인 · OG 태그 · PWA 설치 배너

---

## 3. ★ 이 변경이 무너뜨리는 전제

**1번 안건에서 세운 규칙 전체가 `isSignedIn()` 위에 서 있다.**
지금 그 말은 "Google 계정이 있다"는 뜻이다. 익명 로그인을 켜는 순간 **"아무나"** 라는 뜻이 된다.

Firebase 공식 블로그가 명시한다 — *"anonymous user tokens can be issued through the Firebase REST API"*
([Best Practices for Anonymous Authentication](https://firebase.blog/posts/2023/07/best-practices-for-anonymous-authentication)).
**앱을 열지 않고도 스크립트로 uid를 무한히 찍어낼 수 있다.**

무엇이 바뀌는지 정확히:

| 규칙 | 지금 의미 | 익명 도입 후 |
| --- | --- | --- |
| `rooms` `allow read: if isSignedIn()` | Google 계정자 전원 | **사실상 공개** — 6자리 코드 10만 개 전수 조회가 스크립트로 가능 |
| `participants` create의 `passwordOk()` | 유지 | **유지** — 비밀번호를 모르면 여전히 못 들어옴 ✅ |
| `game/**` `isMember()` | 유지 | **유지** ✅ |
| 방 생성 | Google 계정 필요 | **무제한 스팸 가능** |

**즉 익명 로그인은 P1(방 목록 공개)을 Low에서 실제 문제로 승격시킨다.**
그래서 이 SPEC은 익명 로그인과 방 목록 제거를 **같이** 처리한다. 하나만 하면 안 된다.

> 근본 대응은 **App Check**(앱에서 온 요청인지 증명)이고 위 블로그도 그것을 권한다.
> 이번 범위에는 넣지 않되 **backlog 최상단**에 올린다.

---

## 4. 설계

### 4-1. 인증 흐름

```
앱 진입
  └─ 기존 세션 있음 → 홈
  └─ 없음 → 닉네임 입력 화면
              ├─ [시작하기]  → signInAnonymously() → users/{uid} 프로필 생성 → 홈
              └─ [Google로 계속] → 기존 Google 흐름 (선택)

프로필 화면
  └─ 익명 사용자에게만 [Google 계정으로 저장하기]
       → linkWithCredential() → uid 유지, 기록 보존
```

**`linkWithCredential`은 uid를 보존**하므로(위 블로그 확인) 방에 들어가 있는 상태로 승격해도 참가자 문서가 끊기지 않는다.

**알려진 한계** — 같은 블로그 기준: 익명 계정은 로그아웃하면 복구 불가, 기기 간 공유 불가.
술자리 1회성 사용에는 문제없다. 프로필 화면 문구로 안내한다.

### 4-2. 규칙 변경 — `rooms` 열거 차단

```js
match /rooms/{code} {
  allow get:  if isSignedIn();   // 코드를 아는 사람만 (단일 문서)
  allow list: if false;          // ★ 쿼리·열거 전면 차단
  ...
}
```

**근거:** 참가자는 코드를 알고 특정 문서 하나를 읽으면 된다. **컬렉션 쿼리는 아무도 필요 없다.**
`get`/`list` 분리는 1번 안건의 `participants`에서 이미 검증된 패턴이다.

이러면 `watchWaitingRooms()`가 죽는다 → §4-3.

> 단일 코드 무작위 대입은 여전히 가능하다. 다만 1회 시도 = 1회 읽기이고 방은 1시간 만료다.
> 대량 열거만 막는 것이 이번 목표이며, 완전 차단은 App Check 몫이다.

### 4-3. 홈 방 목록 제거

- `HomeScreen`의 「테이블 위의 방」 섹션 삭제
- `RoomRepository.watchWaitingRooms()` · `waitingRoomsProvider` 삭제
- 홈에는 **[방 만들기] · [코드로 참가하기]** 둘만 남는다

친구 방에 들어가는 유일한 경로가 **코드**가 되며, 다음 안건에서 **링크·QR**이 추가된다.

### 4-4. `open_in_chrome.js` 완화

강제 `intent://` 리다이렉트를 제거하고 **배너만** 남긴다.
Google **승격**은 여전히 팝업이 필요하므로, 인앱 브라우저로 판별되면 프로필 화면의 승격 버튼 옆에 안내 문구를 띄운다.

---

## 5. 예상 함정

### 5-1. Firebase 콘솔 설정이 선행 조건이다

- **익명 제공업체 활성화** 없이는 `signInAnonymously()`가 `operation-not-allowed`로 실패한다
- 익명 계정 자동 정리(30일 초과 삭제)는 **Identity Platform 업그레이드가 필요**하다(위 블로그).
  업그레이드하지 않으면 익명 계정이 무한 누적된다 — **비용·정책 판단이 필요하므로 사람이 결정**할 것

### 5-2. 기존 Google 사용자 세션

이미 로그인한 사용자는 그대로 유지되어야 한다. `AuthGate`가 `user.isAnonymous`로 분기하되 **기존 흐름을 건드리지 말 것.**

### 5-3. 닉네임이 두 곳에 생긴다

지금 닉네임은 `user.displayName ?? '익명'`에서 온다. 익명 사용자는 `displayName`이 없으므로
**입력받은 닉네임을 `createProfileIfNotExists`에 전달**해야 한다. 시그니처 변경이 필요하다.

### 5-4. `watchWaitingRooms` 제거의 파급

`home_screen_test.dart`가 이 목록을 검증하고 있을 가능성이 높다. 테스트 수정이 함께 필요하다.

### 5-5. 규칙 테스트의 `allow list: if false` 확인 방법

`getDocs(collection(db,'rooms'))`가 실패해야 한다. **`getDoc`은 계속 성공**해야 하므로 반드시 쌍으로 검증할 것.

---

## 6. 수용 기준

`A` = 익명 사용자, `G` = Google 사용자.

### 규칙 (에뮬레이터)

| # | 시나리오 | 기대 |
| --- | --- | --- |
| 1 | 익명 uid로 `rooms/{code}` **단일 문서** get | 성공 |
| 2 | 익명 uid로 `rooms` 컬렉션 **list/query** | `PERMISSION_DENIED` |
| 3 | Google uid로 `rooms` 컬렉션 list | `PERMISSION_DENIED` (동일 규칙) |
| 4 | 익명 uid로 비밀번호 방에 **틀린** proof로 참가 | `PERMISSION_DENIED` |
| 5 | 익명 uid로 비밀번호 방에 **맞는** proof로 참가 | 성공 |
| 6 | 익명 uid로 방 생성 (정상 필드) | 성공 |
| 7 | 익명 uid로 남의 방 삭제 | `PERMISSION_DENIED` |
| 8 | 기존 기준 0–35 | **전부 그대로 통과** (회귀 없음) |

### 앱

| # | 시나리오 | 기대 |
| --- | --- | --- |
| 9 | 로그아웃 상태 진입 → 닉네임 입력 → 시작하기 | 홈 진입, 닉네임 표시 |
| 10 | 익명 상태로 방 생성 → 참가 → 게임 시작 | 정상 |
| 11 | 익명 → Google 승격 후 **uid 불변** | 참가자 문서·프로필 유지 |
| 12 | 기존 Google 세션으로 진입 | 닉네임 화면 없이 바로 홈 |
| 13 | 홈에 방 목록 섹션이 **없다** | — |
| 14 | 프로필 화면: 익명이면 승격 버튼 노출, Google이면 미노출 | — |

### 회귀

| # | 항목 | 기대 |
| --- | --- | --- |
| R1 | `flutter analyze` | warning·error 0 |
| R2 | `flutter test` | 전체 통과 (기존 326 + 신규) |
| R3 | 2 클라이언트 스모크 — 익명 A가 방 생성, 익명 B가 코드로 참가 | 정상 |
| R4 | 카카오톡 인앱 브라우저에서 링크 열기 → 강제 이동 없이 진입·플레이 | 정상 |

**R4가 이 안건의 진짜 목표다.** 규칙·테스트가 다 통과해도 R4가 안 되면 의미가 없다.

---

## 7. 이 SPEC이 검증하지 않는 것

프로토콜 §3-6에 따라 **미리** 적는다. 아래는 이번 기준으로 잡히지 않으므로 BUILD 중 발견하면 backlog로.

- **방 생성 스팸** — 익명 uid는 무한 발급 가능하고, 방 생성 개수 제한이 없다. App Check 또는 rate limit 필요
- **익명 계정 누적** — 자동 정리는 Identity Platform 업그레이드 필요 (§5-1)
- **단일 코드 무작위 대입** — 열거만 막았지 개별 시도는 막지 않았다
- **`users/{uid}` 문서 누적** — 익명 사용자마다 프로필이 생긴다. TTL·정리 정책 없음
- **다기기 이어하기** — 익명 계정의 구조적 한계. Google 승격이 유일한 답
- **1번 안건의 잔여** — B-2(원소 타입) · B-3(배열 길이) · C-2 · N5–N7은 이번 범위 밖

---

## 8. 산출물

```
firestore.rules                                   (rooms get/list 분리)
test_rules/rules.test.js                          (기준 1–8)
lib/src/auth/auth_repository.dart                 (signInAnonymously, linkWithGoogle)
lib/src/auth/nickname_entry_screen.dart           (신규)
lib/src/auth/login_screen.dart                    (Google 전용 → 선택지로 재배치)
lib/src/widgets/auth_gate.dart                    (익명 분기)
lib/src/profile/profile_repository.dart           (닉네임 파라미터)
lib/src/profile/profile_screen.dart               (승격 버튼)
lib/src/home/home_screen.dart                     (방 목록 제거)
lib/src/room/room_repository.dart                 (watchWaitingRooms 제거)
lib/src/room/room_providers.dart                  (waitingRoomsProvider 제거)
web/open_in_chrome.js                             (배너만)
test/…                                            (신규 + 기존 수정)
docs/handoff/2026-09-07-anonymous-auth-build.md
```

---

## 9. Cursor에게

1. **§3을 먼저 읽을 것.** 익명 로그인은 기능 추가가 아니라 **1번 안건에서 세운 보안 전제를 바꾸는 변경**이다. 규칙(§4-2)을 코드보다 먼저 처리할 것.
2. **Firebase 콘솔 익명 제공업체 활성화는 사람 작업**이다. 미활성 상태면 `operation-not-allowed`로 실패하니, 그 경우 **막힌 지점을 명확히 보고**하고 나머지를 진행할 것.
3. 기준 8(기존 0–35 회귀)을 **반드시 함께 돌릴 것.** 이번 변경은 규칙 파일을 건드린다.
4. BUILD 문서에 프로토콜 §3-6의 **3개 절**을 포함할 것 — 특히 "이번 수정이 넓힌 표면"은 이 안건에서 가장 중요하다.
5. 범위 밖 발견은 `backlog.md`에 한 줄만.

---

작성: 2026-09-07 10:25 KST

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-anonymous-auth-spec.md
```
