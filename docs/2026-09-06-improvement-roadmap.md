# 오늘 술래 — 코드베이스 진단 & 발전 방향

작성: 2026-09-06 15:34 KST
대상: `C:\fluter_data\drinking_game\drinking_game` (Flutter 3.12 / Firebase / Riverpod 3)
분석 기준: 현재 로컬 워킹트리 스냅샷

---

## 0. 한 줄 요약

콘텐츠(게임 23종)와 테스트(70여 개 파일)는 이미 개인 프로젝트 수준을 넘었습니다.
**지금 병목은 기능이 아니라 (1) Firestore 보안 규칙, (2) 링크 하나로 들어오는 초대 동선, (3) 게임 1개당 5파일 복붙 구조** 세 가지입니다.
이 셋만 처리하면 "친구한테 링크 던지면 바로 되는 앱"이 됩니다.

---

## 1. 현재 상태 스냅샷

| 영역 | 현황 |
| --- | --- |
| 플랫폼 | Flutter · Android / iOS / Web(Firebase Hosting) |
| 배포 주소 | `https://hyundata-drinking-game.web.app` |
| 인증 | Google 로그인 **전용** (익명 로그인 없음) |
| 상태관리 | flutter_riverpod 3.3 |
| 백엔드 | Cloud Firestore 직접 호출 (**Cloud Functions 없음**) |
| 게임 수 | 카탈로그 23종 = 플레이형 21 + 가이드형 2(병뚜껑·클레오파트라) |
| 테스트 | 위젯/유닛 70여 개 파일 — 커버리지 양호 |
| CI/CD | **없음** (`.github/` 부재) |
| 라우팅 | `MaterialApp(home:)` + 명령형 `Navigator` — **URL 라우팅 없음** |

**잘 되어 있는 것** — 저장소 계층 분리, 테스트 습관, 비밀번호 SHA-256+salt 해싱,
`GamePlayScaffold` 공통 셸, 브랜딩(아이콘·스플래시·PWA manifest), `docs/` 문서화,
카카오·삼성 인터넷 인앱 브라우저 탈출 스크립트(`open_in_chrome.js`).

---

## 2. 문제점 진단

### 2-1. 보안 — 🔴 최우선

현재 `firestore.rules`는 사실상 **"로그인만 하면 전부 허용"** 입니다.

```
match /rooms/{code} {
  allow read:   if request.auth != null;   // ← 모든 방, 모든 필드
  allow update: if request.auth != null;   // ← 아무나 수정
  allow delete: if request.auth != null;   // ← 아무나 삭제
  match /participants/{uid} { allow write: if request.auth != null; }
  match /game/{document=**}  { allow read, write: if request.auth != null; }
}
```

| # | 문제 | 실제 결과 |
| --- | --- | --- |
| S1 | `rooms` 전체 read 허용 | 로그인한 아무나 **모든 방 문서 열람** → `password` 해시 필드까지 노출 |
| S2 | `update` 무제한 | 남의 방 `hostUid`를 자기 uid로 바꿔 **방장 탈취**, `status` 임의 변경 |
| S3 | `delete` 무제한 | 남의 방 **삭제** |
| S4 | `participants` write 무제한 | 참가자 문서를 직접 써서 **비밀번호 우회 입장**, 남을 **강퇴** |
| S5 | `game/**` write 무제한 | 게임 문서 직접 수정 → **턴 무시·패배자 조작** |
| S6 | 비밀번호 검증이 클라이언트에만 존재 | `RoomRepository.joinRoom`의 `RoomPassword.matches`는 우회 가능 (S4와 결합) |
| S7 | 필드 스키마 검증 없음 | 잘못된 타입 write 시 `Room.fromMap`의 `as int` 캐스팅이 앱 전체를 깨뜨림 |

> 지금은 지인 대상이라 실질 피해가 없지만, **공개 배포 순간 그대로 취약점**이 됩니다.
> 규칙 강화는 코드 변경 없이 바로 할 수 있는 가장 비용 대비 효과 큰 작업입니다.

### 2-2. 배포·유입 동선

| # | 문제 | 영향 |
| --- | --- | --- |
| D1 | **URL 라우팅 부재** (`home:` 하나) | `…/r/123456` 같은 초대 링크 불가. 웹 새로고침 시 홈으로, 브라우저 뒤로가기 동작 안 함 |
| D2 | **Google 로그인 필수** | 술자리에서 "구글 로그인부터 하세요"는 이탈 지점. 익명 로그인 미사용 |
| D3 | 초대 수단이 **6자리 코드 구두 전달**뿐 | 링크·QR·카톡 공유 없음 |
| D4 | `open_in_chrome.js`로 Chrome 강제 이동 | D2의 **증상 대응**(구글 팝업이 인앱 브라우저에서 막혀서). 매 진입마다 `intent://` 리다이렉트 → 이탈 위험 |
| D5 | OG 메타태그 없음 | 카톡에 링크 붙여도 **미리보기 카드가 안 뜸** |
| D6 | 릴리즈 서명이 **debug 키** (`build.gradle.kts`) | Play 스토어 업로드 불가 |
| D7 | PWA 설치 유도 UI 없음 | manifest·아이콘·스플래시는 다 준비됐는데 "홈 화면에 추가" 안내가 없음 |
| D8 | 커스텀 도메인 없음 | `hyundata-drinking-game.web.app`은 공유·기억에 불리 |

### 2-3. 아키텍처

| # | 문제 | 근거 |
| --- | --- | --- |
| A1 | **게임 1개 = 5파일 복붙** (`_providers` / `_repository` / `_round` / `_screen` / `_settings_screen`) | `lib/src/game/` 에 110여 개 파일. 새 게임 추가 시 5파일 작성, 공통 수정 시 21곳 반복 |
| A2 | 게임 목록이 **3중 관리** | `gameCatalog`(23) · `playableGameTypeIds`(21) · `buildGameScreen` switch(21) — 셋이 어긋나면 런타임에만 발견 |
| A3 | **문서 드리프트** | `docs/completion-checklist.md`는 "21개 중 19개 플레이"라고 적혀 있으나 실제는 **23종 중 21종** |
| A4 | Firestore 갱신이 **비원자적** | 예: `NunchiRepository.claimNext`가 `get()` → 계산 → `update()`. 두 명이 동시에 누르면 같은 숫자 중복 또는 유실. 전 게임 저장소 공통 패턴 |
| A5 | 정리 로직이 **모든 클라이언트에서 30초마다 실행** | `RoomLobbyScreen`이 `touchLastSeen` + `pruneStaleParticipants`를 각자 폴링 → 참가자 N명이면 읽기 N배, 삭제 경합 발생 |
| A6 | `deleteRoom`이 서브컬렉션을 **하드코딩 열거** (`cards`/`history`/`guesses`) | 새 게임이 서브컬렉션을 추가하면 조용히 **고아 문서** 잔존 |
| A7 | `expiresAt`을 쓰지만 **TTL 정책 흔적 없음** | 저장소에 설정 파일 없음 → Firebase 콘솔 TTL 설정 여부 확인 필요. 미설정이면 방 문서 무한 누적 |
| A8 | 서버 로직 0 | Functions 없이 전부 클라이언트 → 2-1의 보안 문제가 구조적으로 강제됨 |

### 2-4. 운영·품질

| # | 문제 |
| --- | --- |
| Q1 | **CI 없음** — 푸시할 때 테스트가 자동으로 안 돌고, 배포도 수동 `firebase deploy` |
| Q2 | **Firestore 규칙 테스트 없음** — 앱 테스트는 70여 개인데 규칙은 0개 |
| Q3 | `e.toString()`을 그대로 사용자에게 노출 (`create_room_screen`, `join_room_screen`, 각 settings 화면) |
| Q4 | **Crashlytics·Analytics 없음** — 실사용 이탈 지점을 알 수 없음 |
| Q5 | `README.md`가 Flutter 기본 템플릿 43바이트 그대로 |
| Q6 | `analysis_options.yaml`이 기본값 — 프로젝트 규칙 없음 |
| Q7 | 워킹트리에 `flutter_01.log`(4.7KB) 방치 — `.gitignore`의 `*.log`로 커밋은 안 되지만 정리 대상 |

### 2-5. 제품·UX

| # | 문제 |
| --- | --- |
| P1 | 홈 "테이블 위의 방"이 **모든 대기 방을 전체 공개** → 모르는 사람이 난입 |
| P2 | 방 **인원 상한 없음** — 룰렛·눈치 등은 인원이 많아지면 UI가 무너짐 |
| P3 | 결과 **누적 기록·통계 없음** ("오늘의 술래 랭킹" 같은 재방문 동기 부재) |
| P4 | 사운드·햅틱·강한 애니메이션 부족 — **시끄러운 술자리**에서는 시각·촉각 피드백이 핵심 |
| P5 | 19세 이상 고지·음주 책임 문구가 `docs/user-manual.md`에만 있고 **앱 내에는 없음** → 스토어 심사 리스크 |
| P6 | 재접속 복구 없음 — 게임 중 앱을 닫았다 켜면 홈으로 (D1과 동일 원인) |

---

## 3. 발전 방향 — 4단계 로드맵

### Phase 0 · 보안 하드닝 (권장 1주, 코드 변경 최소)

목표: 공개 배포해도 안전한 상태.

1. **`firestore.rules` 재작성**
   - `rooms/{code}` read를 필드 단위로 통제하고 `password`는 클라이언트에 내려보내지 않음
     → 별도 서브문서(`rooms/{code}/private/auth`)로 분리하고 **모든 read 차단**
   - `update`는 방장 또는 참가자만, **변경 가능한 필드를 화이트리스트**로 제한
     (`hostUid`는 현재 방장만 변경 가능, `code`·`createdAt`은 불변)
   - `delete`는 `hostUid == request.auth.uid` 일 때만
   - `participants/{uid}` write는 `uid == request.auth.uid` 일 때만 (강퇴는 방장 예외)
   - `game/**` write는 **참가자 문서가 존재하는 사람만**
     `exists(/databases/$(database)/documents/rooms/$(code)/participants/$(request.auth.uid))`
2. **비밀번호 검증을 서버로** — Cloud Functions callable `joinRoom(code, password)` 신설.
   해시는 함수만 읽고, 통과 시 함수가 참가자 문서를 씀. 클라이언트 검증 로직은 폴백으로만 유지.
3. **규칙 테스트 추가** — `@firebase/rules-unit-testing` + 에뮬레이터로
   "남의 방 삭제 실패 / 비밀번호 우회 실패 / 참가자만 게임 write 성공" 케이스 고정.

> 2번을 미루더라도 **1번만으로 S1~S5는 대부분 막힙니다.** 먼저 규칙부터 올리는 걸 권합니다.

---

### Phase 1 · 배포·초대 동선 (권장 1~2주) — **"배포를 편하게"의 핵심**

목표: **링크 하나 던지면 3초 안에 대기실**.

| 순서 | 작업 | 효과 |
| --- | --- | --- |
| 1 | **익명 로그인 도입** (`signInAnonymously`) — 닉네임만 입력하고 바로 입장, Google 로그인은 "기록 저장하기" 선택지로 강등 | D2 해소. **부수효과로 D4(Chrome 강제 이동)까지 제거 가능** — 구글 팝업이 없으면 카톡 인앱 브라우저에서 그냥 됨 |
| 2 | **go_router 도입** + URL 라우팅 (`/`, `/r/:code`, `/r/:code/play`) | D1·P6 해소. 새로고침·뒤로가기·재접속 복구가 전부 따라옴 |
| 3 | **초대 링크 + QR** — 로비에 `https://<도메인>/r/123456` 복사 버튼 + QR 위젯(`qr_flutter`) + `share_plus` 공유 시트 | D3 해소. 테이블에 QR 띄우면 코드 부를 필요 없음 |
| 4 | **OG 메타태그** — `web/index.html`에 `og:title`·`og:description`·`og:image`(1200×630) 추가 | D5 해소. 카톡에 붙이면 카드 미리보기가 뜸 |
| 5 | **커스텀 도메인 연결** (Firebase Hosting) | D8. 짧고 기억되는 주소 |
| 6 | **PWA 설치 배너** — `beforeinstallprompt` 캡처 후 "홈 화면에 추가" 안내 | D7. 재사용률 상승 |
| 7 | `open_in_chrome.js` **완화** — 강제 리다이렉트 → "Chrome에서 열기" 배너로 다운그레이드 | 1번 완료 후. 이탈 지점 제거 |

**우선순위 근거:** 1·2·3만 끝나도 배포 난이도가 체감상 절반이 됩니다.
1번은 인증 구조 변경이라 `AuthGate` / `profile_repository` / 규칙의 `request.auth.uid` 사용처를
함께 봐야 하니, 2번보다 먼저 착수하되 테스트를 붙여 진행하세요.

---

### Phase 2 · 구조 리팩터링 (권장 2~4주)

목표: 게임 추가 비용을 5파일 → 1파일로.

1. **게임 프레임워크 추출**
   - `TurnBasedGameRepository<TRound>` 추상 클래스로 `_roomRef`/`_gameRef`/`startGame`/`watchRound` 공통화
   - 게임별로는 **라운드 모델 + 상태 전이 함수(reducer)** 만 남김
   - 목표 형태: `GameDefinition(id, label, category, playMode, roundCodec, reducer, screenBuilder)` 하나로 등록
2. **카탈로그 단일 소스화** (A2 해소)
   - `gameCatalog`에서 `playableGameTypeIds`와 라우터 switch를 **파생**시킴
   - 등록 누락을 잡는 테스트 1개 추가 (`catalog의 playMode==play인 항목은 모두 screenBuilder를 가진다`)
3. **동시성 정합성** (A4)
   - 상태 전이를 `runTransaction`으로 감싸고, 라운드 문서에 `version` 필드를 두어 낙관적 잠금
   - 눈치·31·바니바니처럼 **동시 입력이 잦은 게임부터** 적용
4. **정리 로직 서버 이전** (A5·A6·A7)
   - `pruneStaleParticipants`를 스케줄 함수(`onSchedule`, 5분 주기)로 이동, 클라이언트 폴링 제거
   - `deleteRoom`은 재귀 삭제(`firebase-tools` recursiveDelete 또는 Functions)로 교체
   - `expiresAt`에 **Firestore TTL 정책**을 실제로 설정 (콘솔에서 확인)
5. **에러 처리 정리** (Q3) — 예외 → 사용자 문구 매핑 계층 추가

---

### Phase 3 · 운영·성장 (상시)

| 작업 | 내용 |
| --- | --- |
| CI/CD | GitHub Actions: PR에 `flutter analyze` + `flutter test` + 규칙 테스트, main 머지 시 Hosting **preview 채널** 배포 → 수동 승인 후 live |
| 관측 | Crashlytics + Analytics(방 생성/참가/게임 시작/완주 퍼널) — 어디서 이탈하는지 데이터로 확인 |
| 스토어 | Android: 릴리즈 keystore 생성 → `key.properties` → Play 내부 테스트. **또는 PWA를 TWA로 감싸 빠르게 상장** |
| 법적 고지 | 앱 내 19+ 고지 · 음주 책임 문구 · 개인정보처리방침 페이지 (P5, 스토어 필수) |
| 콘텐츠 | 남은 가이드형 2종(병뚜껑·클레오파트라) 처리, 커스텀 미션 팩 공유 |
| 재방문 동기 | 방별 "오늘의 술래" 누적 집계 + 시즌 랭킹 (P3) |
| 연출 | 결과 화면 사운드·햅틱·풀스크린 애니메이션 (P4 — 술자리 앱의 체감 품질은 여기서 갈림) |
| 문서 | `README.md` 재작성(실행/배포 절차), `completion-checklist.md` 수치 갱신(A3) |

---

## 4. 지금 당장 할 일 (Top 5)

| 순위 | 작업 | 예상 소요 | 이유 |
| --- | --- | --- | --- |
| 1 | `firestore.rules` 재작성 + 규칙 테스트 | 1~2일 | 코드 변경 없이 가장 큰 리스크 제거 |
| 2 | 익명 로그인 도입 | 2~3일 | 배포 마찰의 근원. Chrome 강제 이동까지 같이 없앰 |
| 3 | go_router + `/r/:code` 딥링크 | 2~3일 | 링크·QR·재접속 복구가 전부 여기서 파생 |
| 4 | 초대 QR + 공유 버튼 + OG 태그 | 1일 | 3번 위에서 즉시 체감되는 UX |
| 5 | GitHub Actions (analyze + test + preview 배포) | 반나절 | 이후 모든 변경의 안전망 |

---

## 5. 참고 — 확인이 필요한 항목

문서 작성 시점에 로컬 저장소만으로는 확정할 수 없어, **직접 확인이 필요한 것들**입니다.

- Firebase 콘솔에 `rooms.expiresAt` **TTL 정책이 설정되어 있는지** (A7)
- Firebase Auth에서 **익명 로그인 제공업체 활성화 여부**
- Android **SHA-1/SHA-256 지문**이 Firebase 프로젝트에 등록되어 있는지 (모바일 Google 로그인 조건)
- iOS 번들 ID / `GoogleService-Info.plist` 최신 여부
- 마지막 커밋 이후 미반영 변경이 있는지 (`git status` — 워킹트리 최종 수정은 2026-07-29경)

---

작성: 2026-09-06 15:34 KST

```
C:\fluter_data\drinking_game\drinking_game\docs\2026-09-06-improvement-roadmap.md
```
