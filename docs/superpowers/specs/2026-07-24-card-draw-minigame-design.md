# 카드 뽑기 미니게임 설계 문서 (Plan 3)

- 날짜: 2026-07-24
- 상태: 사용자 리뷰 대기
- 기반 스펙: `2026-07-23-drinking-game-design.md` 5절, `2026-07-24-room-system.md` (Plan 2)

## 1. 개요

Plan 2에서 만든 방 시스템 위에, 첫 번째 미니게임인 카드 뽑기 게임을 실제로 구현한다. 방장 또는 위임받은 참가자("게임선택자", `gameSelectorUid`)가 라운드 수/제한시간/미션 중복 허용 여부를 설정한 뒤 게임을 시작하면, 참가자 전원이 동시에 카드를 하나씩 뽑고, 제한시간이 끝나면 못 고른 사람에게 자동으로 카드가 배정되며, 전원의 "닉네임 - 미션" 결과가 공개된다. 방장이 앱을 끄거나 연결이 끊겨도 다른 참가자 클라이언트가 대신 처리를 이어받는다.

원래 스펙(2026-07-23 문서)을 기반으로 하되, 아래 항목은 이번 브레인스토밍에서 구체적으로 확정했다:
- 미션/벌칙 문구는 **기본 제공 목록만** 사용한다 (방장 커스텀 작성은 범위 밖, 다음 계획에서 추가).
- 카드는 **간단한 기능적 디자인**(색상/아이콘)으로 구현한다 (실제 카드 그래픽/애니메이션은 범위 밖).
- 라운드 설정은 **대기실에서 게임 시작 전 전용 화면**에서 하며, 기본값이 미리 채워져 있다.
- 미션 중복 허용 여부는 **게임선택자가 매 게임 시작 시 직접 선택**한다.
- 기본 미션 문구 수가 참가자 수보다 적을 수 있다 — 이 경우 에러로 막지 않고, **초과 인원에게는 "미션 없음" 카드가 자동 배정**된다.
- **"게임 시작"/"다음 라운드"는 `gameSelectorUid` 기준**으로, **"게임 종료"(중도 포기)는 기존처럼 `hostUid` 기준**으로 권한을 나눈다 (방 관리는 방장, 게임 진행은 게임선택자).

### 범위 밖 (향후 별도 계획)
- 방장 커스텀 미션 문구 작성 UI
- 카드 실제 그래픽/애니메이션, 전체적인 화면 디자인 다듬기
- 말하기/맞추기, 반응/순발력, 회전/룰렛배정 카테고리의 다른 미니게임

## 2. 아키텍처

`lib/src/game/` 폴더를 신설한다 (`lib/src/room/`과 병렬, room 시스템 위에서 동작):

- `card.dart` — `Card` 모델
- `game_round.dart` — `GameRound` 모델, `GamePhase` enum
- `default_missions.dart` — 기본 미션/벌칙 문구 상수 목록
- `game_repository.dart` — `GameRepository` (Firestore 접근), 관련 예외
- `game_providers.dart` — Riverpod 프로바이더
- `round_settings_screen.dart` — 게임 시작 전 설정 화면 (게임선택자 전용)
- `card_draw_screen.dart` — 라운드 진행 화면 (picking/revealed 상태 모두 표시)
- `round_history_screen.dart` — "이전 결과 보기" 화면

**기존 파일 수정:**
- `lib/src/room/room_lobby_screen.dart`:
  - `_PlayingPlaceholder`를 제거하고 `CardDrawScreen`으로 교체
  - "게임 시작" 버튼의 표시 조건을 `isHost` → `room.gameSelectorUid == myUid`로 변경
  - 대기실에 "이전 결과 보기" 버튼 추가 (참가자 전원에게 노출)
- `lib/src/room/room_repository.dart`: 변경 없음 (게임 관련 로직은 전부 `GameRepository`가 담당하고, 방 상태 전환에는 기존 `updateStatus`를 재사용)

## 3. 데이터 모델

```
rooms/{code}/game/current
  gameType: "cardDraw"
  roundIndex: number            // 1부터 시작
  totalRounds: number
  pickTimeLimitSec: number      // 10~30
  allowDuplicateMissions: bool
  phase: "picking" | "revealed"
  roundEndsAt: timestamp

rooms/{code}/game/current/cards/{cardId}
  designId: string              // "design1".."design4" 중 하나, 시각적 구분용(단순 색상/아이콘)
  missionText: string           // "미션 없음"이 배정될 수도 있음
  pickedByUid: string | null

rooms/{code}/game/current/history/{roundIndex}
  results: [{ uid: string, nickname: string, missionText: string }]
  completedAt: timestamp
```

**`cards`는 항상 "현재 라운드"만 담는다**: 라운드가 바뀔 때마다(최초 게임 시작 포함, "다음 라운드" 포함) `cards` 서브컬렉션의 기존 문서를 모두 지우고 그 라운드의 새 카드로 다시 채운다. 그렇지 않으면 이전 라운드의 픽 상태가 다음 라운드까지 남아 화면에 섞여 보인다.

**게임 재시작 시 `history` 초기화**: 게임선택자가 대기실에서 다시 "게임 시작"을 누르면(같은 방에서 여러 번 게임을 돌리는 경우), `game/current`의 `history` 서브컬렉션도 먼저 비운다 — 매 게임 세션은 독립적이며, roundIndex 충돌을 피하고 "방이 삭제되면 결과도 사라진다"는 기존 방침과 결을 맞춘다. (반면 "다음 라운드"는 같은 게임 세션 안에서의 진행이므로 `history`는 비우지 않고 라운드별로 계속 누적한다.)

## 4. 라운드 설정 화면

`room.gameSelectorUid == myUid`인 참가자만 대기실에서 "게임 시작"을 누르면 이 화면으로 이동한다.

- **라운드 수**: 숫자 입력, 기본값 1, 최소 1
- **카드 선택 제한시간**: 10~30초 범위, 기본값 20초 (슬라이더 또는 드롭다운)
- **미션 중복 허용**: 스위치, 기본값 켜짐(허용)

"시작" 버튼을 누르면 `GameRepository.startGame(code, totalRounds, pickTimeLimitSec, allowDuplicateMissions)`을 호출한다:
1. 방의 현재 참가자 목록을 읽는다 (N명).
2. `game/current`의 기존 `cards`/`history`를 비운다.
3. `game/current` 문서를 새로 쓴다 (roundIndex=1, phase="picking", roundEndsAt=now+제한시간).
4. N장의 카드를 생성한다 (아래 5절의 미션 배정 로직).
5. 방 상태를 `playing`으로 바꾼다 (기존 `RoomRepository.updateStatus` 재사용).
6. 대기실 → 카드뽑기 화면으로 이동한다 (모든 참가자 클라이언트가 `room.status`/`game/current` 스트림을 통해 자동으로 화면 전환).

에러 케이스: N=0 (참가자가 없는 경우는 방장 본인이 항상 있으므로 실질적으로 발생하지 않음)은 별도 처리하지 않는다.

## 5. 미션 배정 로직 (매 라운드 공통)

참가자 수 N, 기본 미션 목록 크기 M (아래 6절 참고):

- **중복 허용**: N장의 카드 각각에 대해 기본 미션 목록에서 무작위로 하나씩 뽑는다(중복 가능).
- **중복 금지**: 기본 미션 목록을 무작위로 섞어 앞에서부터 `min(N, M)`개를 서로 다른 카드에 배정한다. `N > M`이면 나머지 `N - M`장의 카드는 `missionText = "미션 없음"`으로 채운다.

카드의 `designId`는 미션 배정과 무관하게 `["design1","design2","design3","design4"]`를 순환 배정한다(시각적 구분용, 단순 디자인이므로 색상 정도만 다르게).

## 6. 기본 미션/벌칙 문구 목록 (초안 — 리뷰 시 자유롭게 수정 가능)

```
1. 한 잔 마시기
2. 원샷 하기
3. 오른쪽 사람에게 한 잔 넘기기
4. 왼쪽 사람에게 한 잔 넘기기
5. 지목한 사람과 건배하기
6. 아무나 한 명 지목해서 대신 마시게 하기
7. 노래 한 소절 부르기 (못 하면 마시기)
8. 오늘 있었던 일 하나 말하기 (못 하면 마시기)
9. 왼쪽·오른쪽 사람 모두에게 한 잔씩 돌리기
10. 벌칙 없이 넘어가기
11. 다음 라운드까지 반말 금지 (어기면 마시기)
12. 지목한 사람이 대신 마시기
13. 3초간 정지(부동자세), 못 지키면 마시기
14. 다 같이 건배하기
15. 지목한 사람에게 질문 하나 받고 대답하기 (못 하면 마시기)
```

## 7. 카드 선택 (picking 단계)

- `CardDrawScreen`은 N장의 카드를 카드 뒷면(간단한 색상 카드, `designId`별로 살짝 다른 색)으로 그리드에 표시한다.
- 카드를 탭하면 `GameRepository.pickCard(code, cardId, uid)`를 호출한다: 카드 문서를 읽어 `pickedByUid`가 이미 있으면 아무 것도 하지 않고 "이미 선택된 카드입니다" 스낵바만 보여준다. 비어있으면 배치 쓰기로 `pickedByUid`를 설정한다. (Firestore `runTransaction` 대신, 이 프로젝트 전체에서 이미 써온 "읽기 → 배치 쓰기" 패턴을 그대로 사용한다 — 캐주얼 친구 모임 앱 규모에서 동시 클릭 경쟁 위험은 낮다고 이미 합의된 전제를 그대로 적용.)
- 이미 선택된 카드는 다른 참가자 화면에서도 즉시 비활성화되어 탭할 수 없게 되지만, **누가 선택했는지는 이 단계에서 보이지 않는다** (공개는 revealed 단계에서 한 번에).
- `roundEndsAt` 기준 카운트다운을 화면에 표시한다 (클라이언트 로컬 타이머로 매초 갱신, 실제 기준은 항상 Firestore의 `roundEndsAt`).

## 8. 라운드 종료 처리 & 방장 연결 끊김 대비

- 제한시간이 지나면(`now >= roundEndsAt`이고 아직 `phase == picking`) **방장(hostUid) 클라이언트**가 우선 `GameRepository.resolveRound(code)`를 시도한다.
- `resolveRound`: 아직 아무도 안 뽑은 카드들과, 아직 카드를 못 뽑은 참가자들을 계산해 무작위로 짝지어 배정하고, 모든 참가자의 `{uid, nickname, missionText}`를 모아 `history/{roundIndex}`에 쓰고, `phase`를 `revealed`로 바꾼다. 이미 `phase == revealed`면 아무 것도 하지 않는다(중복 실행 안전).
- 방장이 8초 유예 후에도 처리하지 못하면(연결 끊김 등), **다른 참가자 클라이언트 중 하나**가 대신 같은 `resolveRound`를 시도한다.
- 여러 클라이언트가 거의 동시에 시도해도, 먼저 반영된 쪽만 유효하고 나머지는 "이미 revealed 상태"를 보고 아무 것도 하지 않는다.

## 9. 결과 공개 & 다음 라운드

- `phase == revealed`: 참가자 전원의 "닉네임 - 미션" 리스트를 화면에 표시한다.
- `roundIndex < totalRounds`: 게임선택자에게 "다음 라운드" 버튼이 보인다 → `GameRepository.startNextRound(code)` 호출 → 이전 라운드의 `cards` 문서를 모두 지우고, 그 시점의 참가자 목록을 다시 읽어(라운드 중 강퇴된 사람은 자연히 제외) 새 카드셋을 만들고 `roundIndex+1`, `phase="picking"`, 새 `roundEndsAt`으로 갱신. (`history`는 비우지 않고 그대로 누적.)
- `roundIndex == totalRounds` (마지막 라운드): 게임선택자에게 "대기실로 돌아가기" 버튼이 보인다 → 기존 `RoomRepository.updateStatus(code, RoomStatus.waiting)`을 그대로 호출해 대기실로 복귀한다 (새 저장소 메서드 불필요).
- 언제든(진행 중 어느 단계든) **방장**에게는 기존처럼 "게임 종료" 버튼이 보이며, 누르면 즉시 `updateStatus(waiting)`으로 대기실로 돌아간다 (중도 포기, 기존 Plan 2 동작 그대로 유지).

## 10. 이전 결과 보기

- 대기실 화면(`_WaitingLobby`)에 참가자 전원이 볼 수 있는 "이전 결과 보기" 버튼을 추가한다.
- `RoundHistoryScreen`은 `rooms/{code}/game/current/history`를 `roundIndex` 순으로 읽어 "라운드 N" 별로 "닉네임 - 미션" 리스트를 보여준다.
- 아직 한 게임도 진행하지 않았거나 방금 게임을 재시작해 기록이 비어있으면 "아직 결과가 없습니다" 문구를 보여준다.

## 11. 테스트 전략

Plan 2와 동일하게 `fake_cloud_firestore` + `firebase_auth_mocks`로 실제 동작을 검증하는 통합 테스트 위주로 작성한다:
- `GameRepository`: `startGame`(카드 생성/기존 데이터 초기화/중복 허용·금지·미션 부족 시 "미션 없음" 배정), `pickCard`(정상 선택, 이미 선택된 카드 재선택 시 무시), `resolveRound`(미선택자 자동배정, 이미 revealed면 무시), `startNextRound`, 히스토리 누적.
- 위젯 테스트: `RoundSettingsScreen`(기본값 채워짐, 시작 시 파라미터 전달), `CardDrawScreen`(picking→카드 탭→비활성화, 시간 종료 시뮬레이션→revealed 전환·리스트 표시), `RoomLobbyScreen`의 게임 시작 버튼이 `gameSelectorUid` 기준으로만 보이는지, `RoundHistoryScreen`.

## 12. 다음 계획 (범위 밖)

- 방장 커스텀 미션 문구 작성 UI
- 카드 실제 그래픽/애니메이션
- 다른 카테고리 미니게임(말하기/맞추기, 반응/순발력, 회전/룰렛배정)
