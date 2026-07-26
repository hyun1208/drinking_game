# 룰렛 게임 설계 문서 (Plan 6)

- 날짜: 2026-07-27
- 상태: 사용자 승인됨
- 기반: `2026-07-24-card-draw-minigame-design.md` (Plan 3), `2026-07-26-game-catalog-and-mission-bulk-select-design.md` (Plan 5, 이미 구현·병합됨)

## 1. 개요

"회전·룰렛배정" 분류에 실제로 동작하는 게임인 "룰렛"을 추가한다. 게임선택자가 "돌리기"를 누르면 참가자 중 한 명이 무작위로 뽑히고, 모드에 따라 미션까지 함께 뽑히거나 고정 벌칙 문구를 받는다.

### 범위 밖
- 룰렛이 실제로 회전하는 애니메이션 — 결과는 카드뽑기처럼 단순 텍스트로만 표시한다.
- "말하기·맞추기", "반응·순발력" 분류의 실제 게임 구현.

## 2. 게임 모드

게임선택자가 룰렛 설정 화면에서 두 모드 중 하나를 고른다:

1. **사람 뽑기 모드** (`personOnly`): 참가자 중 한 명이 무작위로 뽑히고, 고정 문구 "당첨! 한 잔 마시기"를 받는다.
2. **사람+미션 뽑기 모드** (`personAndMission`): 참가자 중 한 명과 미션 문구(카드뽑기와 동일한 기본 15개 + 방의 커스텀 미션 목록에서) 하나가 각각 무작위로 뽑혀 그 사람이 그 미션을 수행한다. 미션 선택 UI(체크리스트 + 전체선택/전체취소 + 커스텀 미션 추가/삭제)는 `RoundSettingsScreen`(카드뽑기)과 완전히 동일하게 동작해야 하므로, 공통 위젯으로 추출해 재사용한다(4절 참고).

## 3. 게임 흐름

- "라운드 수"는 카드뽑기와 동일하게 설정 화면에서 미리 정해지고, 그만큼 자동으로 반복된다.
- 각 라운드: 게임선택자만 "돌리기" 버튼을 누를 수 있다. 누르면 서버(Firestore)에 결과가 즉시 기록되지만, 모든 클라이언트 화면에는 "두구두구두구..." 같은 문구가 2초 정도 표시된 뒤(카드뽑기의 조기공개 로직처럼 로컬 타이머 틱 기반 — 실제 벽시계 대기가 필요 없도록 구현) 결과가 공개된다.
- 결과 공개 후: "당첨: {닉네임}"과 (모드에 따라) 미션 문구 또는 고정 벌칙 문구가 표시된다. 마지막 라운드가 아니면 게임선택자에게 "다음 라운드" 버튼이, 마지막 라운드면 "대기실로 돌아가기" 버튼이 보인다 (카드뽑기의 `_RevealedView`와 동일한 패턴).
- 각 라운드 결과는 카드뽑기와 동일한 "이전 결과 보기" 화면에 함께 기록된다.

## 4. 데이터/아키텍처

### 4.1 Firestore 스키마

카드뽑기(Plan 3)와 마찬가지로 `rooms/{code}/game/current` 문서 하나를 방의 "현재 진행 중인 게임 세션"으로 재사용한다(방은 한 번에 하나의 게임만 진행하므로 경로 공유가 자연스러움). `gameType` 필드로 어떤 게임인지 구분한다:

```
rooms/{code}/game/current
  gameType: 'roulette'
  mode: 'personOnly' | 'personAndMission'
  roundIndex: int
  totalRounds: int
  phase: 'idle' | 'revealed'
  missionPool: List<String>   // personAndMission 모드에서만 실제로 쓰이지만 항상 저장(카드뽑기와 동일한 방식)
  resultUid: String?          // phase == 'idle'이면 null
  resultNickname: String?
  resultMissionText: String?
```

`history` 서브컬렉션(`rooms/{code}/game/current/history/{roundIndex}`)은 카드뽑기와 **완전히 동일한 형식**을 그대로 쓴다:
```
{ roundIndex: int, results: [{ uid, nickname, missionText }], completedAt: Timestamp }
```
룰렛은 라운드당 `results`에 항목이 정확히 1개만 들어간다는 점만 다르다 — `RoundResult`/`MissionEntry`/`RoundHistoryScreen`은 수정 없이 그대로 재사용 가능하다(이미 리스트 형태라 항목 개수에 무관하게 동작).

### 4.2 새 파일

- `lib/src/game/roulette_repository.dart` — `RouletteRepository` 클래스. `GameRepository`와 나란히 존재하는 별도 리포지토리(카드뽑기 로직과 얽히지 않음).
  - `startGame({required code, required totalRounds, required mode, List<String>? missionPool})`
  - `spin(String code)` — 참가자 중 무작위 1명 선택(+ `personAndMission`이면 미션도 무작위 1개 선택), 결과를 `game/current`에 즉시 기록하고 `history`에도 즉시 기록, `phase`를 `revealed`로 전환. (카드뽑기의 `pickCard`+`resolveRound`가 하나로 합쳐진 형태 — 참가자의 개별 행동을 기다릴 필요가 없으므로.)
  - `startNextRound(String code)` — `roundIndex` 증가, `phase`를 `idle`로, 결과 필드들을 `null`로 리셋. 기존 라운드의 `mode`/`missionPool`/`totalRounds`는 그대로 재사용.
  - `watchRouletteRound(String code)` — `game/current` 문서를 watch해 `RouletteRound`로 변환. (`history`는 `game/current/history` 경로가 카드뽑기와 완전히 같으므로, 이 리포지토리에 별도 `watchHistory`를 만들지 않는다 — 기존 `GameRepository.watchHistory`/`gameHistoryProvider`가 게임 종류와 무관하게 이미 같은 경로를 읽고 있으므로 `RoundHistoryScreen`은 수정 없이 두 게임의 기록을 모두 보여준다.)
- `lib/src/game/roulette_round.dart` — `RouletteRound` 모델(`gameType, mode, roundIndex, totalRounds, phase, missionPool, resultUid, resultNickname, resultMissionText`)과 `fromMap`.
- `lib/src/game/roulette_settings_screen.dart` — 설정 화면(라운드 수, 모드 라디오 버튼, 모드가 `personAndMission`일 때만 미션 체크리스트 위젯 표시).
- `lib/src/game/roulette_screen.dart` — 실시간 게임 화면("돌리기" 버튼, 결과 공개, 다음 라운드/대기실 복귀 버튼).
- `lib/src/game/mission_checklist.dart` — `RoundSettingsScreen`에서 미션 선택 UI(체크리스트+전체선택/전체취소+커스텀 미션 추가/삭제)를 추출한 공통 위젯. `RoundSettingsScreen`과 `roulette_settings_screen.dart` 양쪽에서 사용.

### 4.3 기존 파일 수정

- `lib/src/game/round_settings_screen.dart` — 미션 선택 UI 부분을 `mission_checklist.dart`의 공통 위젯 호출로 교체(동작은 동일하게 유지).
- `lib/src/game/game_catalog.dart` — "회전·룰렛배정" 분류(`id: roulette`)의 `gameTypes`에 `GameTypeInfo(id: 'roulette', label: '룰렛', available: true)` 추가.
- `lib/src/game/game_type_screen.dart` — 지금은 활성화된 게임 종류를 무조건 `RoundSettingsScreen`으로 보내는데, `gameType.id`를 보고 `'cardDraw'`면 `RoundSettingsScreen`, `'roulette'`면 `RouletteSettingsScreen`으로 분기하도록 수정 (Plan 5 최종 리뷰에서 지적된 항목).
- `lib/src/room/room_lobby_screen.dart` — 지금은 방 상태가 `playing`이면 무조건 `CardDrawScreen`을 보여주는데, `room.selectedGameType`을 보고 `'cardDraw'`면 `CardDrawScreen`, `'roulette'`면 `RouletteScreen`으로 분기하도록 수정.
- **`Room.selectedGameType` 갱신**: Plan 5까지는 이 필드를 건드리지 않기로 했지만(방 생성 시 `'cardDraw'`로 고정, 실제로 쓰는 게임이 하나뿐이라 의미가 없었음), 이제 게임이 2종류가 되어 `RoomLobbyScreen`이 "지금 이 방에서 어떤 게임이 실행 중인지" 알아야 한다. `GameRepository.startGame`과 `RouletteRepository.startGame`이 각자의 기존 배치 커밋(`status: playing`을 쓰는 바로 그 트랜잭션)에 `selectedGameType`도 함께 써서, `roomProvider`라는 단일 스트림만으로 `status`와 `selectedGameType`이 항상 같은 스냅샷에서 원자적으로 갱신되게 한다. (별도의 `game/current.gameType`을 읽는 새 provider를 만드는 방법도 가능하지만, 두 개의 서로 다른 Firestore 스트림이 서로 다른 타이밍에 도착하면서 화면이 잠깐 잘못된 게임으로 전환됐다가 바로잡히는 경합이 생길 수 있어, 이미 구독 중인 `roomProvider` 하나로 통일하는 쪽을 선택한다.)

## 5. 테스트 전략

- `RouletteRepository`: `startGame`이 문서를 올바르게 만드는지(모드별), `spin`이 결과를 즉시 기록하고 `history`에도 기록하는지(모드별로 `missionText`가 고정 문구 또는 무작위 미션인지), `startNextRound`가 `mode`/`missionPool`을 재사용하며 결과 필드를 리셋하는지, 참가자가 1명뿐이어도 정상 동작하는지.
- `RouletteScreen`: `phase == idle`일 때 게임선택자에게만 "돌리기"가 보이는지, 눌렀을 때 잠시 "두구두구두구..."가 보이다 결과가 공개되는지(카드뽑기의 조기공개 테스트에서 썼던 틱 기반 pump 패턴 재사용), 결과 화면에서 다음 라운드/대기실 복귀 버튼이 올바르게 갈리는지.
- `RoundHistoryScreen`: 카드뽑기 라운드와 룰렛 라운드가 섞여 있어도(같은 `history` 컬렉션) 각 라운드가 올바르게 표시되는지(기존 테스트에 룰렛 라운드 케이스 추가 또는 새 테스트로 확인).
- `GameTypeScreen`: `roulette` 게임 종류를 탭하면 `RouletteSettingsScreen`으로, `cardDraw`를 탭하면 여전히 `RoundSettingsScreen`으로 가는지.
- `RoomLobbyScreen`: 방 상태가 `playing`이고 `gameType`이 `roulette`일 때 `RouletteScreen`이, `cardDraw`일 때 `CardDrawScreen`이 보이는지.
- `mission_checklist.dart` 공통 위젯 추출 후 `RoundSettingsScreen`의 기존 테스트가 전부 그대로 통과하는지(리팩터링이므로 동작 변화가 없어야 함).

## 6. 다음 계획 (범위 밖)

- 말하기/맞추기, 반응/순발력 카테고리의 실제 게임 구현
- 룰렛 회전 애니메이션, 카드 실제 그래픽 등 화면 디자인 다듬기
