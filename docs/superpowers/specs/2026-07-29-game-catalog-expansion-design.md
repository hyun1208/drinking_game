# 술자리 게임 카탈로그 확장 설계

- 날짜: 2026-07-29
- 상태: 구현 완료 (플레이형 + 가이드형)
- 원천: `docs/drinking_games_guide.md`
- 기존 구현: `cardDraw`, `roulette`, `choseong`

## 1. 개요

가이드에 정리된 술자리 게임을 앱에 단계적으로 추가한다. 게임마다 디지털화 난이도가 크게 다르므로, **한 번에 전부 플레이 가능하게 만들지 않고** 아래처럼 나눈다.

1. **플레이형** — 앱에서 라운드/턴/결과를 Firestore로 동기화해 진행
2. **가이드형** — 카탈로그에 노출하고 규칙만 보여 주며, 오프라인으로 진행 (디지털 판정 없음)
3. **보류** — 물리 도구·리듬·동시 입력이 핵심이라 현 아키텍처로는 ROI가 낮음 (추후 재검토)

성공 기준: 사용자가 분류 → 종류에서 새 게임을 고를 수 있고, 플레이형은 기존 3게임과 같은 로비/시작/종료 흐름을 탄다.

## 2. 기존 앱과의 매핑

| 가이드 분류 | 카탈로그 `GameCategory.id` | 비고 |
| :--- | :--- | :--- |
| 입문·초보자용 | `reaction` 또는 `talkGuess` (게임별) | 숫자/눈치류 → `reaction`, 대화형 → `talkGuess` |
| 순발력 및 리듬 | `reaction` | 대부분 가이드형 또는 보류 |
| 언어 및 지능형 | `talkGuess` | 훈민정음은 이미 `choseong`으로 구현됨 |
| 모션 및 지목형 | `reaction` | 대부분 가이드형 |
| 지식 및 카테고리형 | `talkGuess` | 단어/노래 잇기 |
| 도구 활용 | `cardGame` / `roulette` | 킹스컵 → `cardGame`, 운 배정류 → `roulette` |

카탈로그 라벨은 유지한다: 카드게임 / 말하기·맞추기 / 반응·순발력 / 회전·룰렛배정.

## 3. 게임별 분류 (디지털 적합성)

### 3.1 플레이형 후보 (앱에서 판정 가능)

| id (제안) | 라벨 | 카테고리 | 난이도 | 핵심 동기화 모델 |
| :--- | :--- | :--- | :--- | :--- |
| `baskin31` | 31 게임 | `reaction` | 낮음 | 턴 순서, 현재 숫자, 마지막 호출자 |
| `upDown` | 업앤다운 | `reaction` | 낮음 | 비밀 정답(호스트/선택자), 추측, 범위 힌트 |
| `subway` | 지하철 게임 | `talkGuess` | 중 | 노선·역 풀, 턴, 중복 검사 |
| `sonByeongHo` | 손병호 게임 | `talkGuess` | 중 | 조건 문구, 참가자별 접은 손가락 수 |
| `kingsCup` | 킹스 컵 | `cardGame` | 중~높 | 카드 덱, 숫자별 룰, 중앙 컵 카운트 |
| `djChain` | 디제잉 | `talkGuess` | 높 | 가수 제시, 턴, 중복(곡 검증은 약하게) |

이미 구현: `choseong`(훈민정음). 가이드의 오프라인 손가락 잡기 룰과 앱 룰은 다를 수 있음 → 설정/규칙 화면에 앱 룰을 명시.

### 3.2 가이드형 (규칙 화면만, `playMode: guide`)

오프라인 진행을 전제로 카탈로그에 `available: true`로 넣고, 탭 시 **규칙 화면**만 연다. `startGame`을 호출하지 않거나, 호출해도 `gameType`이 가이드이며 로비에 “규칙 보기”만 둔다.

후보: `눈치게임`, `딸기`, `홍삼`, `클레오파트라`, `만두`, `출석부`, `바니바니`, `아파트`, `더 게임 오브 데스`, `쥐를 잡자`, `딸기 당근…`, `병뚜껑 꼬리치기`, `이순신`, 카드 업앤다운.

구현 방식(권장): `GameTypeInfo`에 `playMode: play | guide` 추가. 가이드형은 공통 `GameRulesScreen(gameId)` + `docs`에서 추출한 규칙 문자열(또는 `lib/src/game/rules/*.dart` 상수).

### 3.3 보류 (1차 범위 밖)

- 실시간 마이크/박자 감지(딸기·홍삼 등 리듬 판정 자동화)
- 카메라·손 트래킹(아파트, 바니바니 모션)
- 외부 노래 DB 연동(디제잉 정밀 검증) — 디제잉을 넣을 때는 “중복만 체크, 가사는 신뢰”로 약하게 시작 가능
- Linux Firebase 등 플랫폼 이슈와 무관한 게임 로직은 기존 제약 유지

## 4. 공통 아키텍처 (플레이형)

기존 패턴을 재사용한다.

```
설정 화면 → repository.startGame(code, ...)
  → rooms/{code}.status = playing, selectedGameType = <id>
  → rooms/{code}/game/current 문서 + 필요 시 서브컬렉션
로비 → selectedGameType 분기 → XxxScreen
호스트: 게임 종료 → waiting
선택자: 다음 라운드 / 로비 복귀
```

제약(기존과 동일):

- Cloud Functions / `runTransaction` 사용하지 않음 (read-then-write)
- 설정 후 `popUntil(roomLobbyRouteName)`
- 게임당 Repository + Providers + Round 모델 + Settings/Play 화면
- 테스트: fake_cloud_firestore + 위젯 테스트 (기존 choseong/roulette 패턴)

공유할 수 있는 기반(신규 공통 모듈, 선택):

- `TurnOrderHelper` — 참가자 순서 회전 (`baskin31`, `subway`, `upDown`)
- `GameRulesScreen` — 가이드형 + 플레이형 설정 상단 “규칙” 공용
- `game_catalog.dart` — `playMode`, `rulesSummary` 필드 확장

## 5. 단계(Phase) 계획

| Phase | 목표 | 산출물 |
| :--- | :--- | :--- |
| **0** | 카탈로그·규칙 인프라 | `playMode`, `GameRulesScreen`, 가이드 게임 N개 등록, `game_catalog` 확장 |
| **1** | 입문 플레이 2종 | `baskin31`, `upDown` (반응·순발력 카테고리 활성화) |
| **2** | 말하기 확장 | `subway` (+ 선택: `sonByeongHo`) |
| **3** | 카드 확장 | `kingsCup` 또는 카드 업다운 |
| **4** | 가이드형 대량 등록 | 3.2 목록을 규칙 화면으로 일괄 추가 |
| **5+** | 고난이도 | `djChain`, 리듬/모션 자동화 재검토 |

각 Phase는 **별도 구현 계획 문서**로 쪼갠다. 이 문서는 로드맵·제품 결정만 담는다.

## 6. Phase 0 상세 (선행)

1. `GameTypeInfo`에 `playMode`(`play`/`guide`), 선택적 `rulesKey` 추가
2. `lib/src/game/game_rules.dart` — 가이드 본문 맵 (출처: `drinking_games_guide.md`)
3. `GameRulesScreen` — 제목 + 스크롤 규칙 + (가이드형이면) “오프라인으로 즐기세요” 안내
4. `GameTypeScreen` — `guide`면 Rules로, `play`면 기존 Settings로
5. 테스트: 카탈로그에 가이드 항목 노출, 탭 시 규칙 화면

Phase 0만으로도 가이드의 “추가”가 사용자에게 보이기 시작한다.

## 7. Phase 1 상세 (31 + 업앤다운)

### 7.1 31 게임 (`baskin31`)

- 설정: 목표 숫자(기본 31), 한 턴 최대 개수(기본 3)
- 상태: `currentNumber`, `currentTurnUid`, `participantOrder`, `phase: playing|finished`, `loserUid`
- 동작: 현재 턴 유저만 1~N개 선택 → 숫자 증가 → 목표 도달 시 패배·벌칙
- 결과: loser에게 고정 벌칙 문구

### 7.2 업앤다운 (`upDown`)

- 설정: 범위(1~50 / 1~100), 벌칙 대상 모드(`answerer` / `neighbors` — neighbors는 참가자 원형 순서 기준 양옆)
- 상태: `secret`은 선택자만 write, 클라이언트는 스트림에서 참가자에게 secret을 숨기거나(필드 분리/`answers`만 공개) **선택자가 로컬에서만 알고 Firestore에는 min/max 힌트만 갱신**하는 방식 권장
- 동작: 턴마다 추측 → up/down 피드백 → 정답 시 벌칙 대상 reveal

보안 참고: 클라이언트가 Firestore를 직접 읽으므로 완벽한 시크릿은 불가능. “재미용 숨김”(UI에서만 가림)으로 명시하고, 치팅 방지는 범위 밖.

## 8. 범위 밖 (전체 로드맵 공통)

- UI 전면 간결 리디자인 (별도 요청)
- Google 모바일 로그인, 비밀번호 해시
- Cloud Functions 이전
- 가이드 문서의 모든 게임을 플레이형으로 만드는 것

## 9. 리스크

| 리스크 | 대응 |
| :--- | :--- |
| 범위 폭발 | Phase 단위 머지, 가이드형으로 먼저 채움 |
| 게임마다 로비 분기 비대화 | `GameScreenRouter` 또는 id→widget 맵으로 일원화 (Phase 0~1에서 도입 권장) |
| 가이드 vs 앱 룰 불일치 | 규칙 화면에 “앱 규칙” 명시 |
| 턴제 동시 입력 | 서버 트랜잭션 없이 “현재 턴 uid만 버튼 활성”으로 충돌 완화 |

## 10. 승인 요청

검토해 주실 것:

1. **플레이형 / 가이드형 / 보류** 분류가 적절한지
2. **Phase 순서**(0 → 1 → 2…) 동의 여부
3. Phase 1 플레이 게임을 **31 + 업앤다운**으로 할지, 다른 2개를 우선할지

승인 후 Phase 0·1 각각의 구현 계획(`docs/superpowers/plans/…`)을 작성한다.
