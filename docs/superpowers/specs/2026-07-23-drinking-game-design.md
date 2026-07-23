# 온라인 술게임 앱 설계 문서

- 날짜: 2026-07-23
- 상태: 사용자 리뷰 대기

## 1. 개요

여러 종류의 술게임 미니게임을 모아놓은 앱. 참가자는 각자 자신의 폰으로 접속하는 **온라인 멀티플레이어** 방식이며, 방장이 방을 만들고 참가자들이 숫자 코드로 입장한다. 미니게임은 카테고리별로 하나씩 순차적으로 개발한다.

이번 스펙은 다음까지만 다룬다:
- 공통 플랫폼: 로그인/프로필, 방 시스템
- 첫 번째 미니게임: **카드/뽑기 (카드 뽑기 게임)**

### 범위 밖 (향후 별도 스펙)
- 말하기/맞추기, 반응/순발력, 회전/룰렛배정 카테고리의 미니게임
- 프로필 사진 업로드
- 닉네임 부적절 단어 필터링
- 결과 영구 보관(현재는 방이 삭제되면 결과도 함께 삭제됨)

## 2. 기술 스택 & 배포 전략

- **클라이언트**: Flutter
- **인증**: Firebase Authentication (구글 소셜 로그인)
- **데이터/실시간 동기화**: Cloud Firestore
  - 방/참가자/카드 상태를 문서-서브컬렉션 구조로 표현하기 적합하고, 카드 중복 선택 방지도 Firestore 트랜잭션으로 안전하게 처리 가능
- **상태관리**: Riverpod
- **요금제**: Firebase 무료 플랜(Spark) — Cloud Functions(서버 코드) 없이 구현
- **배포 순서**: 1차로 Flutter Web 배포 → 웹에서 정상 동작 확인 후 2차로 Android/iOS 앱 배포
- **앱 패키지/번들 식별자**: `com.hyundata.drinking_game` (기존 `com.example.*`에서 변경 완료 — Android/iOS/macOS/Linux/Windows 전 플랫폼 반영)

## 3. 인증 & 프로필

- 구글 소셜 로그인으로 로그인 (Firebase Auth)
- 최초 로그인 시 사용자 문서 자동 생성, 닉네임은 구글 계정 이름으로 기본값 설정
- 홈 화면의 **"프로필/설정"** 메뉴에서 닉네임을 언제든 변경 가능 (구글 로그인과 별도로 앱 내에서만 쓰이는 별칭)
- 로그아웃 기능 제공
- 닉네임 중복은 허용 (엄격한 유일성 강제 안 함), 부적절 단어 필터링은 범위 밖

### 데이터 모델
`users/{uid}`
- `nickname: string`
- `googleDisplayName: string` (참고용)
- `photoUrl: string`
- `createdAt: timestamp`

## 4. 방(Room) 시스템

### 방 생성
- 방장이 "방 만들기"를 누르면 4~6자리 숫자 코드가 자동 생성되어 `rooms/{code}` 문서로 저장

### 방 참가
- 참가자는 숫자 코드를 입력해 방을 조회하고, 존재하며 상태가 `waiting`이면 `rooms/{code}/participants/{uid}`에 자신을 추가

### 방장 권한
- **참가자 강퇴**: 해당 참가자 문서를 삭제하면 강퇴당한 클라이언트가 실시간 리스너로 감지해 자동으로 방을 나감
- **게임 시작/종료**: `status` 필드 변경이 전원에게 실시간 반영됨. 방장이 게임을 종료하면 모든 참가자가 자동으로 대기실/홈으로 돌아감
- **미니게임 종류 선택**: 방장이 직접 선택하거나, 특정 참가자(`gameSelectorUid`)에게 위임 가능

### 자동 삭제 (무료 플랜, Cloud Functions 없이)
- 방 문서에 `expiresAt` 필드(타임스탬프)를 두고, 방 생성/게임 진행/참가자 활동 등 주요 이벤트마다 `expiresAt = 지금 + 1시간`으로 갱신
- Firestore **TTL(Time-To-Live) 정책**을 `rooms` 컬렉션의 `expiresAt` 필드에 설정 → 만료된 방을 Firestore가 자동으로 삭제
- 참고: TTL 삭제는 즉시 일어나지 않고 다소 지연될 수 있음(방치된 방 정리 용도로는 충분, 정확한 즉시성은 보장 안 함). 이 트레이드오프는 사용자 승인됨

### 결과 히스토리
- 각 라운드 종료 시 결과(라운드 번호, 참가자별 미션/벌칙)를 `rooms/{code}/game/current/history/{roundIndex}`에 누적 저장
- 대기실 화면의 **"이전 결과 보기"** 메뉴에서 방이 삭제되기 전까지 언제든 지난 라운드 결과를 다시 확인 가능
- 방이 삭제되면(TTL 또는 명시적 종료) 기록도 함께 사라짐 — 별도 영구 저장 없음

### 데이터 모델
`rooms/{code}`
- `hostUid: string`
- `code: string`
- `status: "waiting" | "playing" | "ended"`
- `selectedGameType: string`
- `gameSelectorUid: string` (기본값 = hostUid)
- `createdAt: timestamp`
- `lastActivityAt: timestamp`
- `expiresAt: timestamp` (TTL 대상 필드)
- `roundSettings: { totalRounds: number, pickTimeLimitSec: number }`

`rooms/{code}/participants/{uid}`
- `nickname: string`
- `joinedAt: timestamp`

## 5. 카드 뽑기 미니게임

### 사전 설정 (방장 또는 위임받은 사람이 게임 시작 전 설정)
- 라운드 수 (1회 또는 N회)
- 카드 선택 제한시간 (10~30초 사이 직접 설정)
- 미션/벌칙 문구: 기본 제공 목록 + 방장 커스텀 작성 (카드 디자인/종류별로 문구 지정 가능)

### 라운드 진행 흐름
1. 참가자 수(N)만큼의 카드가 예쁜 무늬의 뒷면으로 전원 동일하게 화면에 깔림
2. 모든 참가자가 동시에 자기 폰에서 카드를 하나씩 선택 (Firestore 트랜잭션으로 중복 선택 방지 — 이미 선택된 카드는 다른 사람 화면에서 즉시 비활성화)
3. 제한시간 종료 시:
   - 아직 못 고른 참가자에게는 남은 카드 중 하나가 자동으로 랜덤 배정됨
   - 모든 카드가 동시에 뒤집히며 각자 뽑은 카드의 미션/벌칙 문구가 전원에게 공개됨
   - 카드 애니메이션과 별도로, **"닉네임 - 미션" 전체 리스트**를 방 전체가 볼 수 있는 화면으로 함께 표시
4. 미션은 카드를 뽑은 본인 기준으로 적용 (문구 내용에 따라 다른 사람을 지목하는 것도 가능, 예: "오른쪽 사람에게 넘기기")
5. 다음 라운드가 남아있으면 방장이 **"다음 라운드"** 버튼을 눌러야 다음 라운드 시작 (자동 진행 아님). 마지막 라운드면 결과 요약 후 대기실로 복귀

### 타이머 처리 & 방장 연결 끊김 대비
- `roundEndsAt`(서버 타임스탬프 기준 절대시각)을 기준으로 각 클라이언트가 카운트다운 표시
- 제한시간이 지나면 **방장 클라이언트가 기본적으로** 자동배정 + 결과 공개 처리를 트리거
- 방장이 앱을 끄거나 연결이 끊긴 경우: 유예시간(+5~10초) 후에도 처리가 안 되면 **다른 참가자 클라이언트가 대신 동일한 처리를 시도**
- Firestore 트랜잭션 기반이므로 여러 클라이언트가 동시에 시도해도 안전하게 한 번만 반영됨

### 데이터 모델
`rooms/{code}/game/current`
- `gameType: "cardDraw"`
- `roundIndex: number`
- `totalRounds: number`
- `pickTimeLimitSec: number`
- `phase: "picking" | "revealed"`
- `roundEndsAt: timestamp`

`rooms/{code}/game/current/cards/{cardId}`
- `designId: string` (카드 무늬)
- `missionText: string`
- `pickedByUid: string | null`

`rooms/{code}/game/current/history/{roundIndex}`
- `results: [{ uid, nickname, missionText }]`
- `completedAt: timestamp`

## 6. 향후 작업 (다음 스펙)
- 카드/뽑기 외 나머지 카테고리(말하기/맞추기, 반응/순발력, 회전/룰렛배정) 미니게임 설계
- 프로필 사진 업로드
- 닉네임 부적절 단어 필터링
