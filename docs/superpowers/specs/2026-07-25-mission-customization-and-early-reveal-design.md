# 미션 선택/추가 & 전원 선택 완료 시 즉시 공개 설계 문서 (Plan 4)

- 날짜: 2026-07-25
- 상태: 사용자 승인됨 (자동 진행 지시)
- 기반: `2026-07-24-card-draw-minigame-design.md` (Plan 3, 이미 구현·병합됨)

## 1. 개요

Plan 3(카드 뽑기 미니게임)에 실사용 피드백으로 두 가지를 추가한다:

1. **전원 선택 완료 시 즉시 공개**: 제한시간이 남아있어도, 참가자 전원이 카드를 다 뽑으면 2초 뒤 자동으로 결과를 공개한다.
2. **미션 선택/추가**: 게임선택자가 게임 시작 전 설정 화면에서 기본 미션 15개 중 원하는 것만 체크하고, 원하는 문구를 직접 추가할 수 있다. 추가한 커스텀 미션은 그 방(room)에 저장되어 다음 게임에서도 재사용된다.

Plan 3에서 "범위 밖"으로 미뤄뒀던 "방장 커스텀 미션 문구 작성 UI"를 이번에 구현하는 것이다.

### 범위 밖 (이번에도 하지 않음)
- 미션 카드 디자인/그래픽
- 커스텀 미션을 방이 아닌 계정 단위로 저장(다른 방에서도 재사용)
- 미션 문구에 대한 부적절어 필터링

## 2. 데이터 모델 변경

`rooms/{code}` 문서에 필드 추가:
- `customMissions: List<String>` — 기본값 빈 배열. 방 생성 시 함께 만들어진다. 방이 삭제되면 문서 자체가 지워지므로 별도 정리 로직 불필요.

`rooms/{code}/game/current` 문서: 기존 필드는 그대로 두고, `_assignMissions`가 전역 `defaultMissions` 상수 대신 **호출 시점에 전달받은 미션 목록**을 사용하도록 바뀐다(아래 4절). Firestore 문서 자체에는 어떤 미션이 선택됐는지 별도로 기록하지 않는다 — 각 카드의 `missionText`에 이미 결과가 남기 때문에 충분하다.

## 3. `RoomRepository` 변경

```dart
Future<void> addCustomMission({required String code, required String missionText});
Future<void> removeCustomMission({required String code, required String missionText});
```
- `FieldValue.arrayUnion([missionText])` / `arrayRemove([missionText])`로 원자적으로 처리한다(읽기 없이 바로 반영, 이 프로젝트에서 배열 필드를 다루는 첫 사례이므로 이 원자적 연산을 활용한다).
- `createRoom`이 새 방 문서를 쓸 때 `customMissions: []`를 함께 기록하도록 한 줄 추가한다.
- `Room` 모델에 `customMissions: List<String>` 필드를 추가하고 `fromMap`에서 `(map['customMissions'] as List<dynamic>?)?.cast<String>() ?? []`로 파싱한다(기존 방 문서에는 이 필드가 없을 수 있으므로 null 허용).

## 4. `GameRepository.startGame` / `_assignMissions` 변경

`startGame`이 `missionPool: List<String>` 파라미터를 새로 받는다(필수 파라미터로 추가 — 이 시점에는 항상 설정 화면에서 계산된 목록이 전달되므로 기본값을 둘 필요 없음):

```dart
Future<void> startGame({
  required String code,
  required int totalRounds,
  required int pickTimeLimitSec,
  required bool allowDuplicateMissions,
  required List<String> missionPool,
})
```

`_assignMissions`/`_dealCards`가 전역 상수 `defaultMissions` 대신 이 `missionPool`을 사용하도록 바뀐다. `startNextRound`는 매 라운드 같은 미션 풀을 재사용해야 하므로, `startGame`이 `game/current` 문서에 `missionPool: List<String>` 필드로 함께 저장해두고 `startNextRound`가 그 문서에서 다시 읽어 사용한다(라운드 도중 방장이 미션 풀을 바꿀 방법이 없으므로 게임 세션 내내 고정).

`GameRound` 모델에 `missionPool: List<String>` 필드를 추가하고 `fromMap`에서 파싱한다.

미션 부족 시 "미션 없음" 배정, 중복 허용/금지 로직은 Plan 3 그대로 유지 — 대상 목록만 `defaultMissions`에서 `missionPool`로 바뀐다.

## 5. `RoundSettingsScreen` 변경

새 섹션 "미션 선택"을 라운드 수/제한시간/중복 허용 스위치 아래에 추가한다:

- `defaultMissions`(15개) + `room.customMissions`(방에 저장된 커스텀 미션들)를 합쳐 체크박스 목록으로 스크롤 가능한 영역에 표시한다.
- **전부 기본 체크된 상태로 시작**(지금까지 이 화면의 다른 항목들과 같은 "기본값이 채워져 있으면 좋겠다" 방침 유지) — 원치 않는 항목은 체크 해제.
- 각 커스텀 미션 항목 옆에는 삭제(X) 아이콘 — 누르면 `RoomRepository.removeCustomMission` 호출, 체크리스트에서도 즉시 사라진다.
- 하단에 텍스트 입력창 + "추가" 버튼: 누르면 `RoomRepository.addCustomMission` 호출 → 방에 저장되고, 체크리스트 맨 아래에 **체크된 상태로** 새로 나타난다.
- "시작" 버튼을 누르면 그 순간 체크된 항목들만 모아 `missionPool`로 만들어 `GameRepository.startGame(..., missionPool: selected)`을 호출한다.
- **검증**: 체크된 미션이 하나도 없으면 "미션을 하나 이상 선택해주세요" 에러 메시지를 보여주고 시작을 막는다(기존 방 이름 빈 값 검증과 같은 패턴).

## 6. `CardDrawScreen` — 전원 선택 완료 시 즉시 공개

- `_CardDrawScreenState`가 `gameCardsProvider`도 함께 지켜보도록 바뀐다(지금은 `_PickingView`만 지켜보고 있었음).
- 카드 목록이 갱신될 때마다 "모든 카드의 `pickedByUid`가 채워졌는지"를 확인한다. 처음으로 전원 완료 상태가 된 시점을 `_allPickedAt`(로컬 `DateTime`)에 기록한다.
- 기존의 1초 주기 타이머(`_resolveTimer`)가 매초 다음 두 조건을 함께 확인하도록 확장한다:
  - (기존) `now >= roundEndsAt`이면 방장은 즉시, 다른 참가자는 8초 유예 후 `resolveRound` 시도.
  - (신규) `_allPickedAt != null`이고 `now >= _allPickedAt + 2초`이면, **역할과 무관하게 모든 클라이언트**가 즉시 `resolveRound`를 시도한다(이미 전원이 다 뽑았으므로 자동배정할 대상이 없어 방장 우선순위를 둘 필요가 없음 — `resolveRound`는 이미 중복 호출에 안전).
  - 어느 조건이든 먼저 만족되는 쪽으로 `resolveRound`가 호출되고, 기존과 동일하게 `_resolveAttempted` 플래그로 중복 호출을 막는다.
- `_PickingView`가 전원 완료 상태일 때 카운트다운 대신 "모두 선택했습니다! 2초 후 결과를 공개합니다..." 문구를 보여준다.

## 7. 테스트 전략

Plan 3와 동일하게 `fake_cloud_firestore` + `firebase_auth_mocks`로 실제 동작을 검증하는 통합 테스트 위주로 작성한다:
- `RoomRepository`: `addCustomMission`/`removeCustomMission`(배열 추가/삭제 반영 확인), `createRoom`이 `customMissions: []`로 시작하는지.
- `GameRepository`: `startGame`이 전달받은 `missionPool`만 사용해 카드를 배정하는지(전역 `defaultMissions`를 참조하지 않는지), `startNextRound`가 원래 게임 시작 때의 `missionPool`을 그대로 재사용하는지, `missionPool`이 빈 리스트로 호출되면 어떻게 되는지는 이 계층에서 막지 않고 `RoundSettingsScreen`의 검증에 맡긴다(계약상 최소 1개는 있다고 가정).
- `RoundSettingsScreen`: 기본 15개 + 커스텀 미션이 전부 체크된 채로 나타나는지, 체크 해제 후 시작하면 그 미션이 `missionPool`에서 빠지는지, 새 커스텀 미션 추가 시 방에 저장되고 체크된 채 나타나는지, 삭제 아이콘으로 지우면 방에서도 사라지는지, 아무것도 체크 안 하고 시작하면 에러가 뜨는지.
- `CardDrawScreen`: N명 전원이 카드를 다 뽑으면(제한시간이 한참 남아있어도) 2초 뒤 자동으로 공개되는지 — Plan 3에서 정립한 것과 같은 원칙으로, 실제 2초가 지나길 기다리는 대신 `_allPickedAt`에 해당하는 시각을 이미 과거로 미리 세팅해두는 방식으로 테스트한다(타이머 자체는 가짜로 흘려보내되 `DateTime.now()`는 실제 시계이므로).

## 8. 다음 계획 (범위 밖)

- 카드 실제 그래픽/애니메이션, 화면 디자인 다듬기
- 다른 미니게임 카테고리(말하기/맞추기, 반응/순발력, 회전/룰렛배정)
