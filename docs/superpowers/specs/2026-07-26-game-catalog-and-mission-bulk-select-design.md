# 게임 분류/종류 선택 & 미션 전체선택·전체취소 설계 문서 (Plan 5)

- 날짜: 2026-07-26
- 상태: 사용자 승인됨 (자동 진행 지시)
- 기반: `2026-07-25-mission-customization-and-early-reveal-design.md` (Plan 4, 이미 구현·병합됨)

## 1. 개요

실사용 피드백으로 두 가지를 추가한다:

1. **미션 전체선택/전체취소**: `RoundSettingsScreen`의 미션 체크리스트에서 한 번에 전부 체크하거나 전부 해제할 수 있는 버튼을 추가한다.
2. **게임 분류/종류 선택**: 앞으로 게임 종류가 많이 늘어날 예정이므로, "게임 시작"을 누르면 곧바로 카드뽑기 설정 화면으로 가는 대신 먼저 게임 분류(카드게임/말하기·맞추기/반응·순발력/회전·룰렛배정)를 고르고, 그 안에서 게임 종류(현재는 카드뽑기 1개)를 고른 뒤에야 게임 설정 화면으로 넘어가도록 한다.

### 범위 밖 (이번에도 하지 않음)
- 카드뽑기 외의 실제 게임 구현(말하기/맞추기, 반응/순발력, 회전/룰렛배정 등) — 이번엔 분류/종류 선택 UI 뼈대만 만들고, 4개 분류 중 "카드게임" 안의 "카드 뽑기"만 실제로 동작한다.
- `Room.selectedGameType` 필드를 실제 선택값으로 갱신하는 로직 — 지금도 `'cardDraw'`로 고정되어 있고 실질적으로 동작하는 게임이 하나뿐이라, 이 필드를 room 생성 시 하드코딩된 값 그대로 둔다. 여러 게임이 실제로 구현되는 시점에 다시 다룬다.
- 카드 실제 그래픽/애니메이션, 화면 디자인 다듬기

## 2. 미션 전체선택/전체취소

`RoundSettingsScreen`의 "미션 선택" 라벨 옆에 텍스트 버튼 두 개를 추가한다:
- **"전체 선택"**: 현재 목록에 있는 모든 미션(기본 15개 + 방에 저장된 커스텀 미션)을 `_selectedMissions`에 전부 추가한다.
- **"전체 취소"**: `_selectedMissions`를 전부 비운다.

기존의 "미션을 하나 이상 선택해주세요" 검증(`_start()`의 `_selectedMissions.isEmpty` 가드)은 그대로 두고 별도 로직을 추가하지 않는다 — 전체 취소 후 시작을 누르면 자연히 그 에러가 뜬다.

## 3. 게임 카탈로그 데이터 구조

새 파일 `lib/src/game/game_catalog.dart`에 정적 목록으로 정의한다:

```dart
class GameTypeInfo {
  const GameTypeInfo({required this.id, required this.label, required this.available});

  final String id;
  final String label;
  final bool available;
}

class GameCategory {
  const GameCategory({required this.id, required this.label, required this.gameTypes});

  final String id;
  final String label;
  final List<GameTypeInfo> gameTypes;

  bool get hasAvailableGame => gameTypes.any((type) => type.available);
}

const gameCatalog = <GameCategory>[
  GameCategory(
    id: 'cardGame',
    label: '카드게임',
    gameTypes: [
      GameTypeInfo(id: 'cardDraw', label: '카드 뽑기', available: true),
    ],
  ),
  GameCategory(id: 'talkGuess', label: '말하기·맞추기', gameTypes: []),
  GameCategory(id: 'reaction', label: '반응·순발력', gameTypes: []),
  GameCategory(id: 'roulette', label: '회전·룰렛배정', gameTypes: []),
];
```

분류에 활성화된(`available: true`) 게임 종류가 하나도 없으면(`hasAvailableGame == false`) 그 분류 자체가 "준비중" 취급을 받는다. 게임 종류가 있더라도 그 종류의 `available`이 `false`이면 그 항목만 "준비중" 취급을 받는다(지금은 해당하는 항목이 없지만, 향후 한 분류 안에 구현된 게임과 안 된 게임이 섞일 수 있으므로 항목 단위로도 지원한다).

## 4. 새 화면 2개

### `GameCategoryScreen`
- `gameCatalog`의 4개 분류를 리스트로 보여준다.
- `hasAvailableGame`이 `true`인 분류(현재는 "카드게임"만)는 탭 가능. 탭하면 `GameTypeScreen(category: category)`으로 이동.
- `hasAvailableGame`이 `false`인 분류는 회색 텍스트 + "준비중" 배지로 표시하고 탭이 비활성화된다(`onTap: null`).

### `GameTypeScreen`
- 전달받은 `GameCategory`의 `gameTypes`를 리스트로 보여준다. 항목이 하나뿐이어도(현재 카드게임처럼) 항상 이 화면을 거친다.
- `available: true`인 항목은 탭 가능. 탭하면 해당 게임의 설정 화면으로 이동한다 — 지금은 `id == 'cardDraw'`인 경우만 존재하므로 `RoundSettingsScreen(code: code)`로 이동한다.
- `available: false`인 항목은 회색 텍스트 + "준비중" 배지, 탭 비활성화.

두 화면 모두 방 `code`를 파라미터로 받아 다음 화면에 그대로 전달한다.

## 5. 네비게이션 변경

`RoomLobbyScreen`의 "게임 시작" 버튼(`ElevatedButton`, `room.gameSelectorUid == myUid`일 때만 표시)이 기존에는 `RoundSettingsScreen`으로 바로 이동했으나, 이제 `GameCategoryScreen(code: code)`로 이동하도록 바뀐다.

흐름: 게임 시작 → 분류 선택(카드게임 탭) → 종류 선택(카드 뽑기 탭) → 게임 설정(`RoundSettingsScreen`, 기존 그대로) → 카드뽑기 게임 시작.

## 6. 데이터 모델 변경 없음

`Room.selectedGameType`은 건드리지 않는다. 게임 분류/종류 선택은 순수 클라이언트 내비게이션 단계이며, Firestore에 저장되는 값은 이번 범위에서 바뀌지 않는다.

## 7. 테스트 전략

- `GameCategoryScreen`: 4개 분류가 모두 보이는지, "카드게임"만 탭 가능하고 나머지 3개는 "준비중" 배지와 함께 탭이 안 먹는지(탭해도 화면 전환이 안 일어나는지), "카드게임" 탭 시 `GameTypeScreen`으로 넘어가는지.
- `GameTypeScreen`: 전달받은 분류의 게임 종류가 보이는지, "카드 뽑기" 탭 시 `RoundSettingsScreen`으로 넘어가는지(해당 화면의 특징적인 위젯, 예: "라운드 수" 텍스트가 보이는지로 확인).
- `RoomLobbyScreen`: "게임 시작" 버튼이 이제 `GameCategoryScreen`으로 이동하는지(기존 "바로 `RoundSettingsScreen`으로 이동" 검증 테스트를 갱신).
- `RoundSettingsScreen`: "전체 선택" 클릭 시 모든 체크박스가 체크되는지, "전체 취소" 클릭 시 전부 해제되고 그 상태로 시작하면 에러가 뜨는지.

## 8. 다음 계획 (범위 밖)

- 말하기/맞추기, 반응/순발력, 회전/룰렛배정 카테고리의 실제 게임 구현
- 카드 실제 그래픽/애니메이션, 화면 디자인 다듬기
