# 방 인원 0명 자동 정리 설계 문서 (Plan 7)

- 날짜: 2026-07-27
- 상태: 사용자 승인됨

## 1. 개요

방장이 앱을 종료하거나 네트워크가 끊기는 등 "무단 종료"가 발생하면, 명시적으로 "나가기"/"방 삭제"를 누르지 않는 한 참가자 문서가 그대로 남아있어 방이 계속 살아있는 것처럼 보인다. 서버(Cloud Functions) 없이 Flutter 클라이언트 + Firestore만으로 동작하는 현재 구조에서, 클라이언트 하트비트 방식으로 이 문제를 완화한다:

- 방에 머무는 동안(대기실/카드뽑기/룰렛 진행 중 전부) 30초마다 자기 자신의 참가자 문서에 `lastSeenAt`을 갱신한다.
- 같은 주기로, 방을 보고 있는 아무 클라이언트나 "10분 넘게 갱신되지 않은 참가자"를 찾아 정리한다.
- 방장이 미응답 상태로 판정되면 방 전체를 삭제한다(기존 "방장이 나가기를 누르면 방이 삭제된다"는 규칙과 동일선상).
- 방장은 응답 중인데 다른 참가자만 미응답이면 그 참가자만 제거한다. 게임선택자였다면 방장에게 자동으로 회수한다.

### 범위 밖
- Cloud Functions 등 서버 측 정리 — 이번에도 순수 클라이언트+Firestore로만 구현한다.
- 기존 `expiresAt`(마지막 활동 후 1시간) TTL 정책 변경 — 이 기능은 그 TTL을 대체하는 게 아니라 보완한다. 아무도 방을 보고 있지 않은 극단적인 경우(전원이 동시에 앱을 꺼서 하트비트/정리가 전혀 안 도는 경우)에는 기존 TTL이 최종 안전망 역할을 그대로 한다.

## 2. 타이밍

- 하트비트 주기: 30초.
- 미응답(stale) 판정 기준: `lastSeenAt`이 **10분** 이상 갱신되지 않음.
- `lastSeenAt` 필드 자체가 없는 참가자(이 기능 배포 이전에 만들어졌거나, 아직 첫 하트비트가 돌기 전인 참가자)는 미응답으로 판정하지 않는다 — 배포 직후 활성 참가자를 오탐으로 삭제하는 것을 막기 위함.

## 3. 데이터 모델

`rooms/{code}/participants/{uid}` 문서에 `lastSeenAt: Timestamp` 필드를 추가한다(생성 시 `FieldValue.serverTimestamp()`로 초기화, 하트비트마다 갱신). 이 필드는 UI에 노출할 필요가 없으므로 `Participant` 모델(`lib/src/room/participant.dart`)에는 파싱하지 않는다 — `RoomRepository` 내부에서만 raw Firestore 데이터로 다룬다(기존 `Room.password`를 `hasPassword`로만 파생시켜 노출하던 것과 같은 원칙).

## 4. RoomRepository 변경

```dart
Future<void> touchLastSeen({required String code, required String uid});
Future<void> pruneStaleParticipants({required String code});
```

- `createRoom`/`joinRoom`이 참가자 문서를 만들 때 `lastSeenAt: FieldValue.serverTimestamp()`를 함께 기록한다.
- `touchLastSeen`은 자기 자신의 참가자 문서의 `lastSeenAt`만 갱신한다(하트비트 본체).
- `pruneStaleParticipants`:
  1. 참가자 전체와 방 문서를 읽는다.
  2. `lastSeenAt`이 없는 참가자는 건너뛴다(미응답 판정 제외).
  3. `lastSeenAt`이 10분보다 오래된 참가자를 "미응답"으로 분류한다.
  4. 방장(`hostUid`)이 미응답 목록에 있거나 참가자 문서 자체가 없으면 → 기존 `deleteRoom`을 그대로 호출하고 종료한다.
  5. 그 외의 미응답 참가자들은 배치로 삭제한다. 그중 `gameSelectorUid`가 있었다면 `gameSelectorUid`를 `hostUid`로 되돌린다.
  6. 삭제 후 남은 참가자가 0명이면(이론상 4번에서 이미 걸러지지만 방어적으로) 방을 삭제한다.

## 5. RoomLobbyScreen 변경

`RoomLobbyScreen`을 `ConsumerStatefulWidget`으로 바꾼다(현재는 `ConsumerWidget`). 위젯이 마운트되어 있는 동안(대기실이든 카드뽑기/룰렛 진행 중이든 이 위젯 자체는 항상 화면 트리에 남아있고, `build()`가 내부적으로 다른 화면을 반환할 뿐이므로) 30초 주기 `Timer.periodic`으로 매 틱마다:
1. `roomRepositoryProvider.touchLastSeen(code: code, uid: myUid)` 호출.
2. `roomRepositoryProvider.pruneStaleParticipants(code: code)` 호출.

방이 이미 삭제된 경우(위젯이 `popUntil`로 정리되는 기존 로직) 타이머는 `dispose()`에서 취소한다.

## 6. 테스트 전략

- `RoomRepository.touchLastSeen`: 참가자 문서의 `lastSeenAt`이 갱신되는지.
- `RoomRepository.pruneStaleParticipants`:
  - `lastSeenAt`이 없는 참가자는 그대로 남아있는지(오탐 방지).
  - 10분 이내로 갱신된 참가자는 남아있는지.
  - 10분 넘게 갱신 안 된 비-방장 참가자는 제거되는지, 그 사람이 게임선택자였다면 방장에게 회수되는지.
  - 방장이 미응답이면 방 전체(참가자/게임 서브컬렉션 포함)가 삭제되는지.
- `RoomLobbyScreen`: 타이머가 30초마다 두 리포지토리 메서드를 호출하는지(카드뽑기 조기공개 테스트에서 쓴 것과 같은 틱 기반 `tester.pump(Duration)` 패턴).

## 7. 다음 계획 (범위 밖)

- Cloud Functions 기반 서버 측 정리(더 확실하지만 새 인프라 필요)
- 말하기/맞추기, 반응/순발력 카테고리의 실제 게임 구현
