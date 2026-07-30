# 술자리 게임 카탈로그 확장 — 마스터 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> **Spec:** `docs/superpowers/specs/2026-07-29-game-catalog-expansion-design.md`
>
> **Note:** 전체 가이드(21게임)는 단일 구현 사이클에 넣지 않는다. 이 문서는 **Phase 순서와 Phase 0~1의 실행 단위**를 정의한다. Phase 2+는 별도 plan 파일로 분기한다.

**Goal:** `drinking_games_guide.md`의 게임을 앱 카탈로그에 단계적으로 추가하되, 디지털 판정이 가능한 게임은 플레이형으로, 나머지는 규칙 가이드형으로 제공한다.

**Architecture:** 기존 `rooms/{code}/game/current` + 게임별 Repository 패턴을 유지한다. 카탈로그에 `playMode`(play/guide)를 도입하고, 로비의 `selectedGameType` 분기는 공용 라우터로 정리한다.

**Tech Stack:** Flutter, Riverpod, Cloud Firestore, flutter_test / fake_cloud_firestore (신규 패키지 없음).

## Global Constraints

- Firestore `gameType` 문자열은 카탈로그 `id`와 동일해야 한다.
- Cloud Functions / `runTransaction` 사용 금지.
- 설정 화면에서 게임 시작 후 `Navigator.popUntil(ModalRoute.withName(roomLobbyRouteName))`만 사용.
- 가이드형 게임은 `startGame`으로 `status: playing`을 만들지 않는다 — 규칙 화면만 연다.
- 원천 규칙 문구는 `docs/drinking_games_guide.md`와 모순되지 않게 유지하되, 앱 전용 규칙이 있으면 규칙 화면에 “앱 규칙”으로 명시한다.

## File Structure (Phase 0~1)

**Create:**
- `lib/src/game/game_play_mode.dart` — `enum GamePlayMode { play, guide }`
- `lib/src/game/game_rules_data.dart` — 게임 id → 규칙 텍스트
- `lib/src/game/game_rules_screen.dart` — 공통 규칙 화면
- `lib/src/game/game_screen_router.dart` — `selectedGameType` → Widget
- `lib/src/game/baskin31_*.dart` — 모델/repo/providers/settings/screen (Phase 1)
- `lib/src/game/up_down_*.dart` — 동일 (Phase 1)

**Modify:**
- `lib/src/game/game_catalog.dart` — `playMode` 필드, 신규 항목
- `lib/src/game/game_type_screen.dart` — play/guide 분기, id별 설정 라우팅
- `lib/src/room/room_lobby_screen.dart` — `GameScreenRouter` 사용
- 관련 테스트 파일

---

## Phase overview

| Phase | Plan file | Status |
| :--- | :--- | :--- |
| 0 — 카탈로그·규칙 인프라 + 가이드형 등록 | 이 문서 Task 1~4 | 대기 |
| 1 — 31 게임 + 업앤다운 | 이 문서 Task 5~8 | 대기 |
| 2 — 지하철 (+ 손병호) | `2026-07-29-subway-sonbyeongho.md` (추후) | 미작성 |
| 3 — 킹스 컵 | 추후 | 미작성 |
| 4 — 가이드형 잔여 일괄 | 추후 | 미작성 |
| 5+ — 디제잉 등 | 추후 | 미작성 |

---

### Task 1: `GamePlayMode` + 카탈로그 필드 확장

**Files:**
- Create: `lib/src/game/game_play_mode.dart`
- Modify: `lib/src/game/game_catalog.dart`
- Test: `test/src/game/game_catalog_test.dart`

**Interfaces:**
- Produces: `enum GamePlayMode { play, guide }`
- Produces: `GameTypeInfo.playMode` (기본값 `GamePlayMode.play`)
- Produces: 기존 `cardDraw`/`roulette`/`choseong`은 `playMode: play` 유지

- [ ] **Step 1: 실패하는 테스트 추가**

`test/src/game/game_catalog_test.dart`에 추가:

```dart
test('playable games default to play mode', () {
  final cardDraw = gameCatalog
      .expand((c) => c.gameTypes)
      .firstWhere((t) => t.id == 'cardDraw');
  expect(cardDraw.playMode, GamePlayMode.play);
});
```

- [ ] **Step 2: 테스트 실행 → 실패 확인**

```bash
cd drinking_game && flutter test test/src/game/game_catalog_test.dart
```

Expected: FAIL (`playMode` getter 없음)

- [ ] **Step 3: 구현**

`lib/src/game/game_play_mode.dart`:

```dart
enum GamePlayMode { play, guide }
```

`GameTypeInfo`에 `final GamePlayMode playMode` 추가 (constructor 기본값 `GamePlayMode.play`).

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/game_catalog_test.dart
```

- [ ] **Step 5: Commit** (사용자 요청 시에만)

```bash
git add lib/src/game/game_play_mode.dart lib/src/game/game_catalog.dart test/src/game/game_catalog_test.dart
git commit -m "feat: add GamePlayMode to game catalog entries"
```

---

### Task 2: 규칙 데이터 + `GameRulesScreen`

**Files:**
- Create: `lib/src/game/game_rules_data.dart`
- Create: `lib/src/game/game_rules_screen.dart`
- Test: `test/src/game/game_rules_screen_test.dart`

**Interfaces:**
- Produces: `String? gameRulesFor(String gameId)`
- Produces: `GameRulesScreen({required String gameId, required String title})`

- [ ] **Step 1: 실패하는 위젯 테스트**

```dart
testWidgets('shows rules body for known game id', (tester) async {
  await tester.pumpWidget(
    const MaterialApp(
      home: GameRulesScreen(gameId: 'nunchi', title: '눈치게임'),
    ),
  );
  expect(find.textContaining('눈치'), findsWidgets);
});
```

- [ ] **Step 2: 테스트 실행 → 실패**

```bash
flutter test test/src/game/game_rules_screen_test.dart
```

- [ ] **Step 3: `game_rules_data.dart`에 가이드 발췌 등록**

최소 Phase 0 등록 id (가이드형):  
`nunchi`, `strawberry`, `hongsam`, `cleopatra`, `mandu`, `attendance`, `bunny`, `apartment`, `gameOfDeath`, `catchMouse`, `fruitChain`, `bottleCap`, `yiSunShin`, `cardUpDown`

각 본문은 `docs/drinking_games_guide.md` 해당 행의 “진행 방식 및 규칙”을 한국어 그대로 옮긴다.

- [ ] **Step 4: `GameRulesScreen` 구현**

Scaffold + AppBar(title) + 안내 문구(“이 게임은 오프라인으로 진행합니다.”) + 규칙 본문 `SelectableText`/`Text`.

- [ ] **Step 5: 테스트 통과**

```bash
flutter test test/src/game/game_rules_screen_test.dart
```

- [ ] **Step 6: Commit** (사용자 요청 시에만)

---

### Task 3: 카탈로그에 가이드형 등록 + `GameTypeScreen` 분기

**Files:**
- Modify: `lib/src/game/game_catalog.dart`
- Modify: `lib/src/game/game_type_screen.dart`
- Test: `test/src/game/game_type_screen_test.dart`, `test/src/game/game_catalog_test.dart`

**Interfaces:**
- Consumes: `GamePlayMode`, `GameRulesScreen`
- Produces: `reaction`/`talkGuess`/`cardGame`에 가이드 항목 `available: true`, `playMode: guide`

- [ ] **Step 1: 카탈로그 테스트 — `reaction.hasAvailableGame == true` after guides**

- [ ] **Step 2: `GameTypeScreen` — `playMode == guide`이면 `GameRulesScreen`으로 push, play면 기존 settings**

라우팅 맵 예시:

```dart
Widget settingsFor(String id, String code) {
  switch (id) {
    case 'roulette':
      return RouletteSettingsScreen(code: code);
    case 'choseong':
      return ChoseongSettingsScreen(code: code);
    case 'cardDraw':
      return RoundSettingsScreen(code: code);
    default:
      throw StateError('No settings for $id');
  }
}
```

가이드:

```dart
GameRulesScreen(gameId: gameType.id, title: gameType.label)
```

- [ ] **Step 3: 위젯 테스트 — 가이드 항목 탭 시 규칙 화면**

- [ ] **Step 4: Commit** (사용자 요청 시에만)

---

### Task 4: `GameScreenRouter`로 로비 분기 정리

**Files:**
- Create: `lib/src/game/game_screen_router.dart`
- Modify: `lib/src/room/room_lobby_screen.dart`
- Test: `test/src/game/game_screen_router_test.dart`, `test/src/room/room_lobby_screen_test.dart`

**Interfaces:**
- Produces: `Widget buildGameScreen({required String gameType, required String code, required bool isHost})`
- Mapping: `roulette`→Roulette, `choseong`→Choseong, `cardDraw`(default)→CardDraw; 알 수 없는 play 타입은 에러 텍스트

- [ ] **Step 1: 라우터 단위 테스트 (gameType별 runtimeType 또는 Key)**

- [ ] **Step 2: 로비가 라우터만 호출하도록 변경**

- [ ] **Step 3: 기존 로비 테스트 통과**

```bash
flutter test test/src/room/room_lobby_screen_test.dart test/src/game/game_screen_router_test.dart
```

- [ ] **Step 4: Commit** (사용자 요청 시에만)

**Phase 0 완료 조건:** 가이드형 게임이 분류 목록에 보이고, 탭하면 규칙이 보이며, 기존 3 플레이 게임 회귀 테스트 통과.

---

### Task 5: 31 게임 — 모델 + Repository + 테스트

**Files:**
- Create: `lib/src/game/baskin31_round.dart`
- Create: `lib/src/game/baskin31_repository.dart`
- Create: `lib/src/game/baskin31_providers.dart`
- Test: `test/src/game/baskin31_repository_test.dart`

**Interfaces:**
- `Baskin31Round`: `targetNumber`, `maxSay`, `currentNumber`, `currentTurnUid`, `order`(List&lt;String&gt;), `phase`(`playing`/`finished`), `loserUid`
- `Baskin31Repository.startGame({required code, required targetNumber, required maxSay, required participantUids})`
- `Baskin31Repository.sayNumbers({required code, required uid, required count})` — `count` in 1..maxSay, uid must be current turn; if `currentNumber+count >= target` → finished + loser
- `Baskin31Repository.endGame(code)` / `next` 불필요 시 호스트 end만 (단일 매치형)

Firestore `game/current` 필드 예:

```json
{
  "gameType": "baskin31",
  "targetNumber": 31,
  "maxSay": 3,
  "currentNumber": 0,
  "currentTurnUid": "...",
  "order": ["u1", "u2"],
  "phase": "playing",
  "loserUid": null
}
```

- [ ] **Step 1: fake_cloud_firestore로 sayNumbers / 패배 조건 테스트 작성 후 실패 확인**

- [ ] **Step 2: Repository 구현**

- [ ] **Step 3: 테스트 통과**

---

### Task 6: 31 게임 — Settings + Screen + 카탈로그 연결

**Files:**
- Create: `lib/src/game/baskin31_settings_screen.dart`
- Create: `lib/src/game/baskin31_screen.dart`
- Modify: `game_catalog.dart`, `game_type_screen.dart`, `game_screen_router.dart`
- Test: `test/src/game/baskin31_screen_test.dart`, catalog/type/router tests

**UI 요구:**
- 설정: 목표 숫자, 턴당 최대 개수, 시작 → `popUntil` 로비
- 플레이: 현재 숫자, 내 턴이면 1..maxSay 버튼, 종료 시 loser 표시
- 호스트: 게임 종료(대기실)

- [ ] **Step 1: 위젯 테스트 (내 턴 버튼 / 타인 턴 비활성)**

- [ ] **Step 2: 구현 + 카탈로그 `reaction`에 `baskin31` available play**

- [ ] **Step 3: 전체 관련 테스트**

```bash
flutter test test/src/game/baskin31_repository_test.dart test/src/game/baskin31_screen_test.dart
```

---

### Task 7: 업앤다운 — 모델 + Repository

**Files:**
- Create: `lib/src/game/up_down_round.dart`, `up_down_repository.dart`, `up_down_providers.dart`
- Test: `test/src/game/up_down_repository_test.dart`

**Interfaces:**
- Settings: `min`/`max` (기본 1~50), `penaltyMode`: `answerer` | `neighbors`
- State: `low`, `high`, `currentTurnUid`, `order`, `phase`, `secretNumber`(문서에 저장하되 UI는 비선택자에게 숨김 — 스펙 §7.2 치팅 한계 명시), `lastGuess`, `lastHint`(`up`/`down`/`correct`), `penaltyUids`

- [ ] **Step 1: 추측 시 범위 갱신·정답 시 penaltyUids 계산 테스트**

- [ ] **Step 2: 구현**

- [ ] **Step 3: 테스트 통과**

---

### Task 8: 업앤다운 — UI + 라우팅 + 회귀

**Files:**
- Create: `up_down_settings_screen.dart`, `up_down_screen.dart`
- Modify: catalog, type screen, router
- Test: screen + catalog + lobby

- [ ] **Step 1: UI/연결 구현**

- [ ] **Step 2:**

```bash
flutter test
```

Expected: 전체 스위트 PASS

- [ ] **Step 3: Commit** (사용자 요청 시에만)

**Phase 1 완료 조건:** `reaction`에서 31·업앤다운 플레이 가능, 가이드형·기존 3게임 회귀 통과.

---

## Self-review (이 계획)

| Spec 항목 | Task |
| :--- | :--- |
| playMode + Rules 인프라 | Task 1~3 |
| GameScreenRouter | Task 4 |
| baskin31 | Task 5~6 |
| upDown | Task 7~8 |
| Phase 2+ (지하철 등) | 별도 plan — 이 문서에 상세 없음 (의도적 분해) |
| 가이드형 전체 목록 | Task 2~3에 id 목록 고정 |

Placeholder 없음. Phase 2+ 파일명은 승인 후 작성.

---

## 실행 핸드오프

Phase 0~1 구현을 시작할 때:

1. **Subagent-Driven (권장)** — 태스크마다 서브에이전트
2. **Inline Execution** — 이 세션에서 순차 실행

스펙 승인(분류·Phase 순서·Phase 1 게임 선정) 전에는 코드 변경을 시작하지 않는다.
