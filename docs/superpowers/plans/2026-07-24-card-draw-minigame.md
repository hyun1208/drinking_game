# 카드 뽑기 미니게임 구현 계획 (Plan 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 방 시스템(Plan 2) 위에서 실제 카드 뽑기 미니게임을 구현한다 — 게임선택자가 라운드 수/제한시간/미션 중복 여부를 설정하고 게임을 시작하면, 참가자 전원이 동시에 카드를 뽑고, 시간이 끝나면 자동배정 후 결과가 공개되며, 방장 연결이 끊겨도 다른 참가자가 대신 처리를 이어받는다.

**Architecture:** `lib/src/game/` 폴더를 신설한다. `GameRepository`가 `rooms/{code}/game/current` 문서와 그 하위 `cards`/`history` 서브컬렉션을 다루고, Riverpod `StreamProvider.family`가 이를 UI에 연결한다. `RoomLobbyScreen`의 게임 진행 placeholder를 실제 `CardDrawScreen`으로 교체한다.

**Tech Stack:** Flutter, cloud_firestore, flutter_riverpod (기존과 동일, 신규 패키지 없음). 테스트는 기존과 동일하게 firebase_auth_mocks, fake_cloud_firestore 사용.

## Global Constraints

- 미션/벌칙 문구는 `lib/src/game/default_missions.dart`의 기본 제공 목록만 사용한다 (방장 커스텀 작성은 범위 밖, 다음 계획).
- 카드는 색상/아이콘 정도의 간단한 기능적 디자인으로 구현한다 (실제 그래픽/애니메이션은 범위 밖).
- 데이터 모델의 `Card`라는 이름은 Flutter 프레임워크의 `Card` 위젯과 충돌하므로, 모델 클래스명은 `GameCard`로 한다.
- 카드 선택(`pickCard`)과 라운드 처리(`resolveRound`)는 `runTransaction`이 아니라, 이 프로젝트 전체에서 이미 써온 "읽기 → 배치/단일 쓰기" 패턴으로 구현한다 (동시성 위험은 낮다고 이미 합의됨, Plan 2와 동일 전제).
- `cards` 서브컬렉션은 항상 "현재 라운드"만 담는다 — 라운드가 바뀔 때마다(최초 게임 시작 포함, 다음 라운드 포함) 기존 `cards` 문서를 모두 지우고 새로 채운다.
- `history` 서브컬렉션은 게임을 다시 시작할 때(`startGame`)만 초기화하고, 같은 게임 세션 안의 "다음 라운드"(`startNextRound`)에서는 비우지 않고 누적한다.
- 미션 중복 금지 모드에서 참가자 수가 기본 미션 수보다 많으면, 초과 인원에게는 `missionText = "미션 없음"`이 배정된다 (에러로 막지 않음).
- **권한 구분**: "게임 시작"/"다음 라운드"는 `room.gameSelectorUid == 내 uid`인 사람에게만 보인다. "게임 종료"(중도 포기, 대기실로 즉시 복귀)는 기존처럼 `room.hostUid == 내 uid`(방장)에게만 보인다.
- 방 상태를 `playing`/`waiting`으로 바꾸는 것은 항상 기존 `RoomRepository.updateStatus`를 재사용한다 — `GameRepository`가 별도로 방 상태 전환 메서드를 만들지 않는다.
- **타이머 테스트 주의사항**: Flutter 위젯 테스트의 `tester.pump(Duration)`은 `Timer`/`Future.delayed` 콜백을 가상으로 실행시키지만, `DateTime.now()` 자체는 가짜 처리되지 않고 실제 시계를 반환한다. 따라서 라운드 만료 로직을 테스트할 때 `tester.pump(Duration(seconds: N))`으로 실제 N초가 지난 것처럼 기대하면 안 된다 — 대신 `roundEndsAt`을 테스트에서 미리 "이미 과거인 시각"으로 Firestore에 직접 써 두고(`DateTime.now().subtract(...)`), 위젯이 처음 빌드되어 첫 타이머 틱이 한 번 도는 순간(`tester.pump(const Duration(seconds: 1))`)에 이미 만료 상태로 판정되도록 한다.

## File Structure

**Create:**
- `lib/src/game/card.dart` — `GameCard` 모델
- `lib/src/game/game_round.dart` — `GameRound` 모델, `GamePhase` enum
- `lib/src/game/round_result.dart` — `RoundResult`, `MissionEntry` 모델
- `lib/src/game/default_missions.dart` — 기본 미션 목록 상수
- `lib/src/game/game_repository.dart` — `GameRepository`, `CardAlreadyPickedException`
- `lib/src/game/game_providers.dart` — Riverpod 프로바이더
- `lib/src/game/round_settings_screen.dart` — 게임 시작 전 설정 화면
- `lib/src/game/card_draw_screen.dart` — 라운드 진행 화면
- `lib/src/game/round_history_screen.dart` — 이전 결과 보기
- `test/src/game/*_test.dart` — 각 소스 파일에 대응하는 테스트

**Modify:**
- `lib/src/room/room_lobby_screen.dart` — `_PlayingPlaceholder`를 `CardDrawScreen`으로 교체, "게임 시작" 버튼을 `gameSelectorUid` 기준으로 변경, "이전 결과 보기" 버튼 추가
- `test/src/room/room_lobby_screen_test.dart` — 위 변경에 맞춰 테스트 추가/수정

---

### Task 1: 게임 모델 (GameCard, GameRound, RoundResult) & 기본 미션 목록

**Files:**
- Create: `lib/src/game/card.dart`
- Create: `lib/src/game/game_round.dart`
- Create: `lib/src/game/round_result.dart`
- Create: `lib/src/game/default_missions.dart`
- Test: `test/src/game/card_test.dart`
- Test: `test/src/game/game_round_test.dart`
- Test: `test/src/game/round_result_test.dart`

**Interfaces:**
- Consumes: `cloud_firestore`의 `Timestamp`
- Produces: `class GameCard`, `enum GamePhase { picking, revealed }`, `class GameRound`, `class RoundResult`, `class MissionEntry`, `const defaultMissions`, `const noMissionText` — Task 2~9에서 사용

- [x] **Step 1: GameCard 실패하는 테스트 작성**

`test/src/game/card_test.dart`:

```dart
import 'package:drinking_game/src/game/card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap parses a Firestore document map into a GameCard', () {
    final card = GameCard.fromMap('card-1', {
      'designId': 'design1',
      'missionText': '한 잔 마시기',
      'pickedByUid': 'uid-1',
    });

    expect(card.id, 'card-1');
    expect(card.designId, 'design1');
    expect(card.missionText, '한 잔 마시기');
    expect(card.pickedByUid, 'uid-1');
  });

  test('fromMap allows a null pickedByUid', () {
    final card = GameCard.fromMap('card-1', {
      'designId': 'design1',
      'missionText': '한 잔 마시기',
      'pickedByUid': null,
    });

    expect(card.pickedByUid, isNull);
  });
}
```

- [x] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/card_test.dart
```

Expected: FAIL (`card.dart`가 아직 없어서 컴파일 에러)

- [x] **Step 3: GameCard 최소 구현 작성**

`lib/src/game/card.dart`:

```dart
class GameCard {
  const GameCard({
    required this.id,
    required this.designId,
    required this.missionText,
    this.pickedByUid,
  });

  final String id;
  final String designId;
  final String missionText;
  final String? pickedByUid;

  factory GameCard.fromMap(String id, Map<String, dynamic> map) {
    return GameCard(
      id: id,
      designId: map['designId'] as String,
      missionText: map['missionText'] as String,
      pickedByUid: map['pickedByUid'] as String?,
    );
  }
}
```

- [x] **Step 4: GameCard 테스트 통과 확인**

```bash
flutter test test/src/game/card_test.dart
```

Expected: PASS

- [x] **Step 5: GameRound 실패하는 테스트 작성**

`test/src/game/game_round_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/game/game_round.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap parses a Firestore document map into a GameRound', () {
    final roundEndsAt = DateTime(2026, 1, 1, 12, 0, 20);
    final round = GameRound.fromMap({
      'gameType': 'cardDraw',
      'roundIndex': 2,
      'totalRounds': 3,
      'pickTimeLimitSec': 20,
      'allowDuplicateMissions': false,
      'phase': 'picking',
      'roundEndsAt': Timestamp.fromDate(roundEndsAt),
    });

    expect(round.gameType, 'cardDraw');
    expect(round.roundIndex, 2);
    expect(round.totalRounds, 3);
    expect(round.pickTimeLimitSec, 20);
    expect(round.allowDuplicateMissions, isFalse);
    expect(round.phase, GamePhase.picking);
    expect(round.roundEndsAt, roundEndsAt);
  });

  test('fromMap parses the revealed phase', () {
    final round = GameRound.fromMap({
      'gameType': 'cardDraw',
      'roundIndex': 1,
      'totalRounds': 1,
      'pickTimeLimitSec': 20,
      'allowDuplicateMissions': true,
      'phase': 'revealed',
      'roundEndsAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
    });

    expect(round.phase, GamePhase.revealed);
  });
}
```

- [x] **Step 6: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_round_test.dart
```

Expected: FAIL (`game_round.dart`가 아직 없어서 컴파일 에러)

- [x] **Step 7: GameRound 최소 구현 작성**

`lib/src/game/game_round.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

enum GamePhase { picking, revealed }

class GameRound {
  const GameRound({
    required this.gameType,
    required this.roundIndex,
    required this.totalRounds,
    required this.pickTimeLimitSec,
    required this.allowDuplicateMissions,
    required this.phase,
    required this.roundEndsAt,
  });

  final String gameType;
  final int roundIndex;
  final int totalRounds;
  final int pickTimeLimitSec;
  final bool allowDuplicateMissions;
  final GamePhase phase;
  final DateTime roundEndsAt;

  factory GameRound.fromMap(Map<String, dynamic> map) {
    return GameRound(
      gameType: map['gameType'] as String,
      roundIndex: map['roundIndex'] as int,
      totalRounds: map['totalRounds'] as int,
      pickTimeLimitSec: map['pickTimeLimitSec'] as int,
      allowDuplicateMissions: map['allowDuplicateMissions'] as bool,
      phase: GamePhase.values.byName(map['phase'] as String),
      roundEndsAt: (map['roundEndsAt'] as Timestamp).toDate(),
    );
  }
}
```

- [x] **Step 8: GameRound 테스트 통과 확인**

```bash
flutter test test/src/game/game_round_test.dart
```

Expected: PASS

- [x] **Step 9: RoundResult 실패하는 테스트 작성**

`test/src/game/round_result_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/game/round_result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap parses a history document map into a RoundResult', () {
    final completedAt = DateTime(2026, 1, 1, 12);
    final result = RoundResult.fromMap('1', {
      'roundIndex': 1,
      'results': [
        {'uid': 'uid-1', 'nickname': '홍길동', 'missionText': '한 잔 마시기'},
        {'uid': 'uid-2', 'nickname': '김철수', 'missionText': '미션 없음'},
      ],
      'completedAt': Timestamp.fromDate(completedAt),
    });

    expect(result.roundIndex, 1);
    expect(result.completedAt, completedAt);
    expect(result.entries, hasLength(2));
    expect(result.entries.first.uid, 'uid-1');
    expect(result.entries.first.nickname, '홍길동');
    expect(result.entries.first.missionText, '한 잔 마시기');
    expect(result.entries.last.missionText, '미션 없음');
  });
}
```

- [x] **Step 10: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/round_result_test.dart
```

Expected: FAIL (`round_result.dart`가 아직 없어서 컴파일 에러)

- [x] **Step 11: RoundResult 최소 구현 작성**

`lib/src/game/round_result.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

class MissionEntry {
  const MissionEntry({
    required this.uid,
    required this.nickname,
    required this.missionText,
  });

  final String uid;
  final String nickname;
  final String missionText;

  factory MissionEntry.fromMap(Map<String, dynamic> map) {
    return MissionEntry(
      uid: map['uid'] as String,
      nickname: map['nickname'] as String,
      missionText: map['missionText'] as String,
    );
  }
}

class RoundResult {
  const RoundResult({
    required this.roundIndex,
    required this.entries,
    required this.completedAt,
  });

  final int roundIndex;
  final List<MissionEntry> entries;
  final DateTime completedAt;

  factory RoundResult.fromMap(String id, Map<String, dynamic> map) {
    return RoundResult(
      roundIndex: map['roundIndex'] as int,
      entries: (map['results'] as List<dynamic>)
          .map((e) => MissionEntry.fromMap(e as Map<String, dynamic>))
          .toList(),
      completedAt: (map['completedAt'] as Timestamp).toDate(),
    );
  }
}
```

- [x] **Step 12: RoundResult 테스트 통과 확인**

```bash
flutter test test/src/game/round_result_test.dart
```

Expected: PASS

- [x] **Step 13: 기본 미션 목록 작성 (테스트 없음 — 상수 데이터)**

`lib/src/game/default_missions.dart`:

```dart
const defaultMissions = <String>[
  '한 잔 마시기',
  '원샷 하기',
  '오른쪽 사람에게 한 잔 넘기기',
  '왼쪽 사람에게 한 잔 넘기기',
  '지목한 사람과 건배하기',
  '아무나 한 명 지목해서 대신 마시게 하기',
  '노래 한 소절 부르기 (못 하면 마시기)',
  '오늘 있었던 일 하나 말하기 (못 하면 마시기)',
  '왼쪽·오른쪽 사람 모두에게 한 잔씩 돌리기',
  '벌칙 없이 넘어가기',
  '다음 라운드까지 반말 금지 (어기면 마시기)',
  '지목한 사람이 대신 마시기',
  '3초간 정지(부동자세), 못 지키면 마시기',
  '다 같이 건배하기',
  '지목한 사람에게 질문 하나 받고 대답하기 (못 하면 마시기)',
];

const noMissionText = '미션 없음';
```

- [x] **Step 14: 커밋**

```bash
git add lib/src/game/card.dart lib/src/game/game_round.dart lib/src/game/round_result.dart lib/src/game/default_missions.dart test/src/game/card_test.dart test/src/game/game_round_test.dart test/src/game/round_result_test.dart
git commit -m "feat: add game models (GameCard, GameRound, RoundResult) and default missions"
```

---

### Task 2: GameRepository — startGame (카드 배정 로직 포함)

**Files:**
- Create: `lib/src/game/game_repository.dart`
- Test: `test/src/game/game_repository_test.dart`

**Interfaces:**
- Consumes: `FirebaseFirestore`, `RoomStatus`(`lib/src/room/room.dart`), `GameCard`/`GameRound`/`defaultMissions`/`noMissionText` (Task 1)
- Produces: `class GameRepository` — `GameRepository({required FirebaseFirestore firestore})`, `Future<void> startGame({required String code, required int totalRounds, required int pickTimeLimitSec, required bool allowDuplicateMissions})` (Task 3~9에서 사용)

- [x] **Step 1: 실패하는 테스트 작성**

`test/src/game/game_repository_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/game/default_missions.dart';
import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GameRepository startGame', () {
    Future<String> createRoomWithParticipants(
      FirebaseFirestore firestore, {
      required int participantCount,
    }) async {
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      for (var i = 1; i < participantCount; i++) {
        await roomRepository.joinRoom(code: code, uid: 'uid-guest-$i', nickname: '참가자$i');
      }
      return code;
    }

    Future<Map<String, dynamic>> readGameDoc(FirebaseFirestore firestore, String code) async {
      final snapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      return snapshot.data()!;
    }

    Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> readCards(
      FirebaseFirestore firestore,
      String code,
    ) async {
      final snapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      return snapshot.docs;
    }

    test('creates a game/current document and sets the room to playing', () async {
      final firestore = FakeFirebaseFirestore();
      final code = await createRoomWithParticipants(firestore, participantCount: 2);
      final repository = GameRepository(firestore: firestore);

      await repository.startGame(
        code: code,
        totalRounds: 3,
        pickTimeLimitSec: 15,
        allowDuplicateMissions: true,
      );

      final gameData = await readGameDoc(firestore, code);
      expect(gameData['gameType'], 'cardDraw');
      expect(gameData['roundIndex'], 1);
      expect(gameData['totalRounds'], 3);
      expect(gameData['pickTimeLimitSec'], 15);
      expect(gameData['allowDuplicateMissions'], isTrue);
      expect(gameData['phase'], 'picking');

      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('status'), 'playing');
    });

    test('deals one card per participant', () async {
      final firestore = FakeFirebaseFirestore();
      final code = await createRoomWithParticipants(firestore, participantCount: 3);
      final repository = GameRepository(firestore: firestore);

      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );

      final cards = await readCards(firestore, code);
      expect(cards, hasLength(3));
      for (final card in cards) {
        expect(card.get('pickedByUid'), isNull);
        expect(defaultMissions, contains(card.get('missionText')));
      }
    });

    test('assigns "미션 없음" to extra participants when duplicates are disallowed', () async {
      final firestore = FakeFirebaseFirestore();
      final participantCount = defaultMissions.length + 2;
      final code = await createRoomWithParticipants(firestore, participantCount: participantCount);
      final repository = GameRepository(firestore: firestore);

      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: false,
      );

      final cards = await readCards(firestore, code);
      expect(cards, hasLength(participantCount));
      final missionTexts = cards.map((c) => c.get('missionText') as String).toList();
      final noMissionCount = missionTexts.where((m) => m == noMissionText).length;
      expect(noMissionCount, 2);
      final uniqueMissions = missionTexts.where((m) => m != noMissionText).toSet();
      expect(uniqueMissions.length, defaultMissions.length);
    });

    test('clears previous history when starting a new game', () async {
      final firestore = FakeFirebaseFirestore();
      final code = await createRoomWithParticipants(firestore, participantCount: 1);
      await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('history')
          .doc('1')
          .set({
        'roundIndex': 1,
        'results': [],
        'completedAt': FieldValue.serverTimestamp(),
      });
      final repository = GameRepository(firestore: firestore);

      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );

      final historySnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('history')
          .get();
      expect(historySnapshot.docs, isEmpty);
    });
  });
}
```

- [x] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_repository_test.dart
```

Expected: FAIL (`game_repository.dart`가 아직 없어서 컴파일 에러)

- [x] **Step 3: 최소 구현 작성**

`lib/src/game/game_repository.dart`:

```dart
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'default_missions.dart';
import 'game_round.dart';

class GameRepository {
  GameRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;
  final Random _random = Random();

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  CollectionReference<Map<String, dynamic>> _cardsRef(String code) =>
      _gameRef(code).collection('cards');

  CollectionReference<Map<String, dynamic>> _historyRef(String code) =>
      _gameRef(code).collection('history');

  Future<void> _clearCollection(CollectionReference<Map<String, dynamic>> ref) async {
    final snapshot = await ref.get();
    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  List<String> _assignMissions({
    required int participantCount,
    required bool allowDuplicateMissions,
  }) {
    if (allowDuplicateMissions) {
      return [
        for (var i = 0; i < participantCount; i++)
          defaultMissions[_random.nextInt(defaultMissions.length)],
      ];
    }

    final shuffled = List<String>.from(defaultMissions)..shuffle(_random);
    final uniqueCount = participantCount < shuffled.length ? participantCount : shuffled.length;
    final missions = shuffled.take(uniqueCount).toList();
    for (var i = uniqueCount; i < participantCount; i++) {
      missions.add(noMissionText);
    }
    missions.shuffle(_random);
    return missions;
  }

  Future<void> _dealCards({
    required String code,
    required List<String> participantUids,
    required bool allowDuplicateMissions,
  }) async {
    await _clearCollection(_cardsRef(code));
    final missions = _assignMissions(
      participantCount: participantUids.length,
      allowDuplicateMissions: allowDuplicateMissions,
    );
    final batch = _firestore.batch();
    for (var i = 0; i < participantUids.length; i++) {
      batch.set(_cardsRef(code).doc(), {
        'designId': 'design${(i % 4) + 1}',
        'missionText': missions[i],
        'pickedByUid': null,
      });
    }
    await batch.commit();
  }

  Future<void> startGame({
    required String code,
    required int totalRounds,
    required int pickTimeLimitSec,
    required bool allowDuplicateMissions,
  }) async {
    final participantsSnapshot = await _roomRef(code).collection('participants').get();
    final participantUids = participantsSnapshot.docs.map((d) => d.id).toList();

    await _clearCollection(_historyRef(code));

    final batch = _firestore.batch();
    batch.set(_gameRef(code), {
      'gameType': 'cardDraw',
      'roundIndex': 1,
      'totalRounds': totalRounds,
      'pickTimeLimitSec': pickTimeLimitSec,
      'allowDuplicateMissions': allowDuplicateMissions,
      'phase': GamePhase.picking.name,
      'roundEndsAt':
          Timestamp.fromDate(DateTime.now().add(Duration(seconds: pickTimeLimitSec))),
    });
    batch.update(_roomRef(code), {'status': RoomStatus.playing.name});
    await batch.commit();

    await _dealCards(
      code: code,
      participantUids: participantUids,
      allowDuplicateMissions: allowDuplicateMissions,
    );
  }
}
```

- [x] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/game_repository_test.dart
```

Expected: PASS (4개 테스트 모두 통과)

- [x] **Step 5: 커밋**

```bash
git add lib/src/game/game_repository.dart test/src/game/game_repository_test.dart
git commit -m "feat: add GameRepository.startGame with mission dealing"
```

---

### Task 3: GameRepository — pickCard

**Files:**
- Modify: `lib/src/game/game_repository.dart`
- Modify: `test/src/game/game_repository_test.dart`

**Interfaces:**
- Consumes: `GameRepository`(Task 2)
- Produces: `class CardAlreadyPickedException`, `Future<void> pickCard({required String code, required String cardId, required String uid})` (Task 8에서 사용)

- [x] **Step 1: 실패하는 테스트 추가**

`test/src/game/game_repository_test.dart`의 `main()` 안, 기존 `group`이 끝나는 `}` 바로 다음에 추가 (파일 상단 import에 `import 'package:drinking_game/src/game/game_repository.dart';`은 이미 있으므로 그대로 사용):

```dart

  group('GameRepository pickCard', () {
    test('marks an unpicked card as picked', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = GameRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      final cardId = cardsSnapshot.docs.first.id;

      await repository.pickCard(code: code, cardId: cardId, uid: 'uid-host');

      final cardSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .doc(cardId)
          .get();
      expect(cardSnapshot.get('pickedByUid'), 'uid-host');
    });

    test('throws CardAlreadyPickedException for an already-picked card', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final repository = GameRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      final cardId = cardsSnapshot.docs.first.id;
      await repository.pickCard(code: code, cardId: cardId, uid: 'uid-host');

      expect(
        repository.pickCard(code: code, cardId: cardId, uid: 'uid-guest'),
        throwsA(isA<CardAlreadyPickedException>()),
      );
    });
  });
```

- [x] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_repository_test.dart
```

Expected: FAIL (`pickCard`/`CardAlreadyPickedException`이 아직 없어서 컴파일 에러)

- [x] **Step 3: 최소 구현 추가**

`lib/src/game/game_repository.dart` 최상단, `class GameRepository` 선언 바로 앞에 추가:

```dart
class CardAlreadyPickedException implements Exception {
  CardAlreadyPickedException(this.cardId);

  final String cardId;

  @override
  String toString() => '이미 선택된 카드입니다: $cardId';
}

```

그리고 `GameRepository` 클래스의 `startGame` 메서드 바로 다음(클래스 닫는 `}` 이전)에 추가:

```dart

  Future<void> pickCard({
    required String code,
    required String cardId,
    required String uid,
  }) async {
    final cardRef = _cardsRef(code).doc(cardId);
    final snapshot = await cardRef.get();
    if (snapshot.data()?['pickedByUid'] != null) {
      throw CardAlreadyPickedException(cardId);
    }
    await cardRef.update({'pickedByUid': uid});
  }
```

- [x] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/game_repository_test.dart
```

Expected: PASS (6개 테스트 모두 통과)

- [x] **Step 5: 커밋**

```bash
git add lib/src/game/game_repository.dart test/src/game/game_repository_test.dart
git commit -m "feat: add GameRepository.pickCard"
```

---

### Task 4: GameRepository — resolveRound

**Files:**
- Modify: `lib/src/game/game_repository.dart`
- Modify: `test/src/game/game_repository_test.dart`

**Interfaces:**
- Consumes: `GameRepository`(Task 2~3), `RoundResult`(Task 1, 값 검증용)
- Produces: `Future<void> resolveRound(String code)` (Task 8에서 사용)

- [x] **Step 1: 실패하는 테스트 추가**

`test/src/game/game_repository_test.dart`의 `main()` 안, 기존 `group`이 끝나는 `}` 바로 다음에 추가:

```dart

  group('GameRepository resolveRound', () {
    test('assigns unpicked cards to participants who have not picked, and reveals', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final repository = GameRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      await repository.pickCard(code: code, cardId: cardsSnapshot.docs.first.id, uid: 'uid-host');

      await repository.resolveRound(code);

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('phase'), 'revealed');

      final finalCards = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      final pickedUids = finalCards.docs.map((d) => d.get('pickedByUid')).toSet();
      expect(pickedUids, {'uid-host', 'uid-guest'});

      final historySnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('history')
          .doc('1')
          .get();
      expect(historySnapshot.exists, isTrue);
      final results = historySnapshot.get('results') as List<dynamic>;
      expect(results, hasLength(2));
      final nicknames = results.map((r) => r['nickname']).toSet();
      expect(nicknames, {'방장', '참가자'});
    });

    test('does nothing if the round is already revealed', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = GameRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      await repository.resolveRound(code);

      await repository.resolveRound(code);

      final historySnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('history')
          .get();
      expect(historySnapshot.docs, hasLength(1));
    });
  });
```

- [x] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_repository_test.dart
```

Expected: FAIL (`resolveRound`이 아직 없어서 컴파일 에러)

- [x] **Step 3: 최소 구현 추가**

`lib/src/game/game_repository.dart`의 `pickCard` 메서드 바로 다음(클래스 닫는 `}` 이전)에 추가:

```dart

  Future<void> resolveRound(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    if (!gameSnapshot.exists) return;
    final gameData = gameSnapshot.data()!;
    if (gameData['phase'] != GamePhase.picking.name) return;

    final participantsSnapshot = await _roomRef(code).collection('participants').get();
    final cardsSnapshot = await _cardsRef(code).get();

    final pickedUids = <String>{
      for (final doc in cardsSnapshot.docs)
        if (doc.data()['pickedByUid'] != null) doc.data()['pickedByUid'] as String,
    };
    final unpickedParticipantUids = participantsSnapshot.docs
        .map((d) => d.id)
        .where((uid) => !pickedUids.contains(uid))
        .toList()
      ..shuffle(_random);
    final unpickedCardRefs = cardsSnapshot.docs
        .where((doc) => doc.data()['pickedByUid'] == null)
        .map((doc) => doc.reference)
        .toList()
      ..shuffle(_random);

    final assignBatch = _firestore.batch();
    for (var i = 0; i < unpickedParticipantUids.length && i < unpickedCardRefs.length; i++) {
      assignBatch.update(unpickedCardRefs[i], {'pickedByUid': unpickedParticipantUids[i]});
    }
    assignBatch.update(_gameRef(code), {'phase': GamePhase.revealed.name});
    await assignBatch.commit();

    final nicknameByUid = {
      for (final doc in participantsSnapshot.docs) doc.id: doc.data()['nickname'] as String,
    };
    final finalCardsSnapshot = await _cardsRef(code).get();
    final results = finalCardsSnapshot.docs
        .where((doc) => doc.data()['pickedByUid'] != null)
        .map((doc) {
      final pickedUid = doc.data()['pickedByUid'] as String;
      return {
        'uid': pickedUid,
        'nickname': nicknameByUid[pickedUid] ?? '',
        'missionText': doc.data()['missionText'] as String,
      };
    }).toList();

    await _historyRef(code).doc('${gameData['roundIndex']}').set({
      'roundIndex': gameData['roundIndex'],
      'results': results,
      'completedAt': FieldValue.serverTimestamp(),
    });
  }
```

- [x] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/game_repository_test.dart
```

Expected: PASS (8개 테스트 모두 통과)

- [x] **Step 5: 커밋**

```bash
git add lib/src/game/game_repository.dart test/src/game/game_repository_test.dart
git commit -m "feat: add GameRepository.resolveRound"
```

---

### Task 5: GameRepository — startNextRound & watch 스트림

**Files:**
- Modify: `lib/src/game/game_repository.dart`
- Modify: `test/src/game/game_repository_test.dart`

**Interfaces:**
- Consumes: `GameRepository`(Task 2~4), `GameCard`/`GameRound`/`RoundResult`(Task 1)
- Produces: `Future<void> startNextRound(String code)`, `Stream<GameRound?> watchGameRound(String code)`, `Stream<List<GameCard>> watchCards(String code)`, `Stream<List<RoundResult>> watchHistory(String code)` (Task 6~9에서 사용)

- [x] **Step 1: 실패하는 테스트 추가**

`test/src/game/game_repository_test.dart` 상단 import에 다음 두 줄을 추가:

```dart
import 'package:drinking_game/src/game/card.dart';
import 'package:drinking_game/src/game/game_round.dart';
import 'package:drinking_game/src/game/round_result.dart';
```

`main()` 안, 기존 `group`이 끝나는 `}` 바로 다음에 추가:

```dart

  group('GameRepository startNextRound and watch streams', () {
    test('startNextRound deals a fresh set of cards and advances roundIndex', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final repository = GameRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 2,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      await repository.resolveRound(code);

      await repository.startNextRound(code);

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('roundIndex'), 2);
      expect(gameSnapshot.get('phase'), 'picking');

      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      expect(cardsSnapshot.docs, hasLength(2));
      for (final card in cardsSnapshot.docs) {
        expect(card.get('pickedByUid'), isNull);
      }

      final historySnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('history')
          .get();
      expect(historySnapshot.docs, hasLength(1));
    });

    test('watchGameRound emits the current round', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = GameRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );

      final round = await repository.watchGameRound(code).first;

      expect(round?.roundIndex, 1);
      expect(round?.phase, GamePhase.picking);
    });

    test('watchCards emits the current cards', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = GameRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );

      final cards = await repository.watchCards(code).first;

      expect(cards, hasLength(1));
    });

    test('watchHistory emits round results ordered by roundIndex', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = GameRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 2,
        pickTimeLimitSec: 20,
        allowDuplicateMissions: true,
      );
      await repository.resolveRound(code);
      await repository.startNextRound(code);
      await repository.resolveRound(code);

      final history = await repository.watchHistory(code).first;

      expect(history.map((r) => r.roundIndex), [1, 2]);
    });
  });
```

- [x] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_repository_test.dart
```

Expected: FAIL (`startNextRound`/`watchGameRound`/`watchCards`/`watchHistory`가 아직 없어서 컴파일 에러)

- [x] **Step 3: 최소 구현 추가**

`lib/src/game/game_repository.dart` 상단 import에 추가:

```dart
import 'card.dart';
import 'round_result.dart';
```

`resolveRound` 메서드 바로 다음(클래스 닫는 `}` 이전)에 추가:

```dart

  Future<void> startNextRound(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    final gameData = gameSnapshot.data()!;
    final nextRoundIndex = (gameData['roundIndex'] as int) + 1;
    final pickTimeLimitSec = gameData['pickTimeLimitSec'] as int;
    final allowDuplicateMissions = gameData['allowDuplicateMissions'] as bool;

    final participantsSnapshot = await _roomRef(code).collection('participants').get();
    final participantUids = participantsSnapshot.docs.map((d) => d.id).toList();

    await _gameRef(code).update({
      'roundIndex': nextRoundIndex,
      'phase': GamePhase.picking.name,
      'roundEndsAt':
          Timestamp.fromDate(DateTime.now().add(Duration(seconds: pickTimeLimitSec))),
    });

    await _dealCards(
      code: code,
      participantUids: participantUids,
      allowDuplicateMissions: allowDuplicateMissions,
    );
  }

  Stream<GameRound?> watchGameRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return GameRound.fromMap(snapshot.data()!);
    });
  }

  Stream<List<GameCard>> watchCards(String code) {
    return _cardsRef(code).snapshots().map(
          (snapshot) => snapshot.docs.map((doc) => GameCard.fromMap(doc.id, doc.data())).toList(),
        );
  }

  Stream<List<RoundResult>> watchHistory(String code) {
    return _historyRef(code).orderBy('roundIndex').snapshots().map(
          (snapshot) =>
              snapshot.docs.map((doc) => RoundResult.fromMap(doc.id, doc.data())).toList(),
        );
  }
```

- [x] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/game_repository_test.dart
```

Expected: PASS (12개 테스트 모두 통과)

- [x] **Step 5: 커밋**

```bash
git add lib/src/game/game_repository.dart test/src/game/game_repository_test.dart
git commit -m "feat: add GameRepository.startNextRound and watch streams"
```

---

### Task 6: Game Riverpod 프로바이더

**Files:**
- Create: `lib/src/game/game_providers.dart`
- Test: `test/src/game/game_providers_test.dart`

**Interfaces:**
- Consumes: `firestoreProvider`(`lib/src/profile/profile_providers.dart`), `GameRepository`/`GameRound`/`GameCard`/`RoundResult`(Task 1~5)
- Produces: `gameRepositoryProvider`(`Provider<GameRepository>`), `gameRoundProvider`(`StreamProvider.family<GameRound?, String>`), `gameCardsProvider`(`StreamProvider.family<List<GameCard>, String>`), `gameHistoryProvider`(`StreamProvider.family<List<RoundResult>, String>`) — Task 7~10에서 사용

- [x] **Step 1: 실패하는 테스트 작성**

`test/src/game/game_providers_test.dart`:

```dart
import 'package:drinking_game/src/game/game_providers.dart';
import 'package:drinking_game/src/game/game_round.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gameRoundProvider emits the started round', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await container.read(gameRepositoryProvider).startGame(
          code: code,
          totalRounds: 1,
          pickTimeLimitSec: 20,
          allowDuplicateMissions: true,
        );

    final subscription = container.listen(gameRoundProvider(code), (_, __) {});
    addTearDown(subscription.close);

    final round = await container.read(gameRoundProvider(code).future);

    expect(round?.phase, GamePhase.picking);
  });

  test('gameCardsProvider emits the dealt cards', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await container.read(gameRepositoryProvider).startGame(
          code: code,
          totalRounds: 1,
          pickTimeLimitSec: 20,
          allowDuplicateMissions: true,
        );

    final subscription = container.listen(gameCardsProvider(code), (_, __) {});
    addTearDown(subscription.close);

    final cards = await container.read(gameCardsProvider(code).future);

    expect(cards, hasLength(1));
  });

  test('gameHistoryProvider emits round results', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = container.read(gameRepositoryProvider);
    await repository.startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    await repository.resolveRound(code);

    final subscription = container.listen(gameHistoryProvider(code), (_, __) {});
    addTearDown(subscription.close);

    final history = await container.read(gameHistoryProvider(code).future);

    expect(history, hasLength(1));
  });
}
```

- [x] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_providers_test.dart
```

Expected: FAIL (`game_providers.dart`가 아직 없어서 컴파일 에러)

- [x] **Step 3: 최소 구현 작성**

`lib/src/game/game_providers.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'card.dart';
import 'game_repository.dart';
import 'game_round.dart';
import 'round_result.dart';

final gameRepositoryProvider = Provider<GameRepository>((ref) {
  return GameRepository(firestore: ref.watch(firestoreProvider));
});

final gameRoundProvider = StreamProvider.family<GameRound?, String>((ref, code) {
  return ref.watch(gameRepositoryProvider).watchGameRound(code);
});

final gameCardsProvider = StreamProvider.family<List<GameCard>, String>((ref, code) {
  return ref.watch(gameRepositoryProvider).watchCards(code);
});

final gameHistoryProvider = StreamProvider.family<List<RoundResult>, String>((ref, code) {
  return ref.watch(gameRepositoryProvider).watchHistory(code);
});
```

- [x] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/game_providers_test.dart
```

Expected: PASS (3개 테스트 모두 통과)

- [x] **Step 5: 커밋**

```bash
git add lib/src/game/game_providers.dart test/src/game/game_providers_test.dart
git commit -m "feat: add Riverpod providers for game state"
```

---

### Task 7: RoundSettingsScreen

**Files:**
- Create: `lib/src/game/round_settings_screen.dart`
- Test: `test/src/game/round_settings_screen_test.dart`

**Interfaces:**
- Consumes: `gameRepositoryProvider`(Task 6)
- Produces: `class RoundSettingsScreen extends ConsumerStatefulWidget` (`RoundSettingsScreen({required String code})`) — Task 10에서 사용

- [x] **Step 1: 실패하는 테스트 작성**

`test/src/game/round_settings_screen_test.dart`:

```dart
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/round_settings_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpSettings(
    WidgetTester tester, {
    required FakeFirebaseFirestore firestore,
    required String code,
  }) {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: RoundSettingsScreen(code: code)),
      ),
    );
  }

  testWidgets('shows default values and starts the game with them', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    expect(find.text('1'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('totalRounds'), 1);
    expect(gameSnapshot.get('pickTimeLimitSec'), 20);
    expect(gameSnapshot.get('allowDuplicateMissions'), isTrue);
  });

  testWidgets('increasing the round count changes the value passed to startGame', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('totalRounds'), 2);
  });
}
```

- [x] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/round_settings_screen_test.dart
```

Expected: FAIL (`round_settings_screen.dart`가 아직 없어서 컴파일 에러)

- [x] **Step 3: 최소 구현 작성**

`lib/src/game/round_settings_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'game_providers.dart';

class RoundSettingsScreen extends ConsumerStatefulWidget {
  const RoundSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<RoundSettingsScreen> createState() => _RoundSettingsScreenState();
}

class _RoundSettingsScreenState extends ConsumerState<RoundSettingsScreen> {
  int _totalRounds = 1;
  int _pickTimeLimitSec = 20;
  bool _allowDuplicateMissions = true;
  bool _isStarting = false;

  Future<void> _start() async {
    setState(() => _isStarting = true);
    try {
      await ref.read(gameRepositoryProvider).startGame(
            code: widget.code,
            totalRounds: _totalRounds,
            pickTimeLimitSec: _pickTimeLimitSec,
            allowDuplicateMissions: _allowDuplicateMissions,
          );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('게임 설정')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Row(
              children: [
                const Text('라운드 수'),
                const Spacer(),
                IconButton(
                  onPressed: _totalRounds > 1 ? () => setState(() => _totalRounds--) : null,
                  icon: const Icon(Icons.remove),
                ),
                Text('$_totalRounds'),
                IconButton(
                  onPressed: () => setState(() => _totalRounds++),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            Row(
              children: [
                const Text('제한시간(초)'),
                Expanded(
                  child: Slider(
                    value: _pickTimeLimitSec.toDouble(),
                    min: 10,
                    max: 30,
                    divisions: 20,
                    label: '$_pickTimeLimitSec',
                    onChanged: (value) => setState(() => _pickTimeLimitSec = value.round()),
                  ),
                ),
                Text('$_pickTimeLimitSec'),
              ],
            ),
            SwitchListTile(
              title: const Text('미션 중복 허용'),
              value: _allowDuplicateMissions,
              onChanged: (value) => setState(() => _allowDuplicateMissions = value),
            ),
            const SizedBox(height: 24),
            if (_isStarting)
              const CircularProgressIndicator()
            else
              ElevatedButton(onPressed: _start, child: const Text('시작')),
          ],
        ),
      ),
    );
  }
}
```

- [x] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/round_settings_screen_test.dart
```

Expected: PASS (2개 테스트 모두 통과)

- [x] **Step 5: 커밋**

```bash
git add lib/src/game/round_settings_screen.dart test/src/game/round_settings_screen_test.dart
git commit -m "feat: add RoundSettingsScreen"
```

---

### Task 8: CardDrawScreen (라운드 진행 화면)

**Files:**
- Create: `lib/src/game/card_draw_screen.dart`
- Test: `test/src/game/card_draw_screen_test.dart`

**Interfaces:**
- Consumes: `gameRoundProvider`, `gameCardsProvider`, `gameHistoryProvider`, `gameRepositoryProvider`, `CardAlreadyPickedException`(Task 6, Task 3), `roomProvider`, `roomRepositoryProvider`, `RoomStatus`(`lib/src/room/room_providers.dart`, `lib/src/room/room.dart`), `authStateChangesProvider`
- Produces: `class CardDrawScreen extends ConsumerStatefulWidget` (`CardDrawScreen({required String code, required bool isHost})`) — Task 10에서 사용

- [x] **Step 1: 실패하는 테스트 작성**

`test/src/game/card_draw_screen_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/card_draw_screen.dart';
import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpCardDraw(
    WidgetTester tester, {
    required FakeFirebaseFirestore firestore,
    required MockFirebaseAuth firebaseAuth,
    required String code,
    required bool isHost,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: CardDrawScreen(code: code, isHost: isHost)),
      ),
    );
  }

  Future<void> expireRoundNow(FakeFirebaseFirestore firestore, String code) {
    return firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .update({'roundEndsAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(seconds: 1)))});
  }

  testWidgets('picking phase shows one card per participant', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final roomRepository = RoomRepository(firestore: firestore);
    final code = await roomRepository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
    await GameRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);

    expect(find.byIcon(Icons.help_outline), findsNWidgets(2));
  });

  testWidgets('tapping an unpicked card marks it picked', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await GameRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);
    await tester.tap(find.byIcon(Icons.help_outline).first);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.lock), findsOneWidget);
  });

  testWidgets('tapping an already-picked card shows a snackbar', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final roomRepository = RoomRepository(firestore: firestore);
    final code = await roomRepository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
    final gameRepository = GameRepository(firestore: firestore);
    await gameRepository.startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    final cardsSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .collection('cards')
        .get();
    await gameRepository.pickCard(code: code, cardId: cardsSnapshot.docs.first.id, uid: 'uid-guest');

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);
    await tester.tap(find.byIcon(Icons.lock));
    await tester.pump();

    expect(find.text('이미 선택된 카드입니다'), findsOneWidget);
  });

  testWidgets('host client auto-resolves the round once it has already expired', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await GameRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    await expireRoundNow(firestore, code);

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('phase'), 'revealed');
    expect(find.textContaining('결과'), findsOneWidget);
  });

  testWidgets('non-host client resolves the round after the grace period if the host has not',
      (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-guest', displayName: 'Guest'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final roomRepository = RoomRepository(firestore: firestore);
    final code = await roomRepository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
    await GameRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    // Already 9 seconds past expiry -> already past the 8-second host grace period.
    await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .update({
      'roundEndsAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(seconds: 9))),
    });

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: false);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('phase'), 'revealed');
  });

  testWidgets('revealed phase shows results and lets the game selector return to the lobby',
      (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final gameRepository = GameRepository(firestore: firestore);
    await gameRepository.startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    await gameRepository.resolveRound(code);

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);
    await tester.pumpAndSettle();

    expect(find.text('방장'), findsOneWidget);
    expect(find.text('대기실로 돌아가기'), findsOneWidget);

    await tester.tap(find.text('대기실로 돌아가기'));
    await tester.pumpAndSettle();

    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('status'), 'waiting');
  });
}
```

- [x] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/card_draw_screen_test.dart
```

Expected: FAIL (`card_draw_screen.dart`가 아직 없어서 컴파일 에러)

- [x] **Step 3: 최소 구현 작성**

`lib/src/game/card_draw_screen.dart`:

```dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'game_providers.dart';
import 'game_repository.dart';
import 'game_round.dart';
import 'round_result.dart';

class CardDrawScreen extends ConsumerStatefulWidget {
  const CardDrawScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<CardDrawScreen> createState() => _CardDrawScreenState();
}

class _CardDrawScreenState extends ConsumerState<CardDrawScreen> {
  Timer? _resolveTimer;
  bool _resolveAttempted = false;

  @override
  void dispose() {
    _resolveTimer?.cancel();
    super.dispose();
  }

  void _scheduleResolveCheck(GameRound round) {
    _resolveTimer?.cancel();
    _resolveAttempted = false;
    _resolveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      if (now.isBefore(round.roundEndsAt) || _resolveAttempted) return;
      final graceDeadline = round.roundEndsAt.add(const Duration(seconds: 8));
      final shouldAttempt = widget.isHost || now.isAfter(graceDeadline);
      if (shouldAttempt) {
        _resolveAttempted = true;
        ref.read(gameRepositoryProvider).resolveRound(widget.code);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(gameRoundProvider(widget.code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';

    ref.listen(gameRoundProvider(widget.code), (previous, next) {
      final round = next.value;
      if (round != null && round.phase == GamePhase.picking) {
        _scheduleResolveCheck(round);
      } else {
        _resolveTimer?.cancel();
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('카드 뽑기'),
        actions: [
          if (widget.isHost)
            TextButton(
              onPressed: () => ref
                  .read(roomRepositoryProvider)
                  .updateStatus(code: widget.code, status: RoomStatus.waiting),
              child: const Text('게임 종료', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: roundAsync.when(
        data: (round) {
          if (round == null) return const Center(child: CircularProgressIndicator());
          if (round.phase == GamePhase.picking) {
            return _PickingView(code: widget.code, round: round, myUid: myUid);
          }
          return _RevealedView(code: widget.code, round: round);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) {
          debugPrint('CardDrawScreen error: $error');
          return Center(child: Text('오류: $error'));
        },
      ),
    );
  }
}

class _PickingView extends ConsumerStatefulWidget {
  const _PickingView({required this.code, required this.round, required this.myUid});

  final String code;
  final GameRound round;
  final String myUid;

  @override
  ConsumerState<_PickingView> createState() => _PickingViewState();
}

class _PickingViewState extends ConsumerState<_PickingView> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cardsAsync = ref.watch(gameCardsProvider(widget.code));
    final remaining = widget.round.roundEndsAt.difference(DateTime.now()).inSeconds;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('남은 시간: ${remaining > 0 ? remaining : 0}초'),
        ),
        Expanded(
          child: cardsAsync.when(
            data: (cards) => GridView.count(
              crossAxisCount: 3,
              padding: const EdgeInsets.all(16),
              children: [
                for (final card in cards)
                  GestureDetector(
                    onTap: card.pickedByUid == null
                        ? () async {
                            try {
                              await ref.read(gameRepositoryProvider).pickCard(
                                    code: widget.code,
                                    cardId: card.id,
                                    uid: widget.myUid,
                                  );
                            } on CardAlreadyPickedException {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('이미 선택된 카드입니다')),
                                );
                              }
                            }
                          }
                        : null,
                    child: Card(
                      color: card.pickedByUid == null ? Colors.indigo : Colors.grey,
                      child: Center(
                        child: Icon(
                          card.pickedByUid == null ? Icons.help_outline : Icons.lock,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) {
              debugPrint('CardDrawScreen cards error: $error');
              return Center(child: Text('오류: $error'));
            },
          ),
        ),
      ],
    );
  }
}

class _RevealedView extends ConsumerWidget {
  const _RevealedView({required this.code, required this.round});

  final String code;
  final GameRound round;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(gameHistoryProvider(code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final isGameSelector = ref.watch(roomProvider(code)).value?.gameSelectorUid == myUid;
    final isLastRound = round.roundIndex >= round.totalRounds;

    return historyAsync.when(
      data: (history) {
        final matches = history.where((r) => r.roundIndex == round.roundIndex).toList();
        final entries = matches.isEmpty ? const <MissionEntry>[] : matches.first.entries;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('라운드 ${round.roundIndex} 결과'),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final entry in entries)
                    ListTile(title: Text(entry.nickname), subtitle: Text(entry.missionText)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: isGameSelector
                  ? ElevatedButton(
                      onPressed: () => isLastRound
                          ? ref
                              .read(roomRepositoryProvider)
                              .updateStatus(code: code, status: RoomStatus.waiting)
                          : ref.read(gameRepositoryProvider).startNextRound(code),
                      child: Text(isLastRound ? '대기실로 돌아가기' : '다음 라운드'),
                    )
                  : const Text('게임선택자가 다음 단계를 진행할 때까지 기다려주세요.'),
            ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) {
        debugPrint('CardDrawScreen history error: $error');
        return Center(child: Text('오류: $error'));
      },
    );
  }
}
```

- [x] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/card_draw_screen_test.dart
```

Expected: PASS (6개 테스트 모두 통과)

- [x] **Step 5: 커밋**

```bash
git add lib/src/game/card_draw_screen.dart test/src/game/card_draw_screen_test.dart
git commit -m "feat: add CardDrawScreen with timer-driven round resolution"
```

---

### Task 9: RoundHistoryScreen

**Files:**
- Create: `lib/src/game/round_history_screen.dart`
- Test: `test/src/game/round_history_screen_test.dart`

**Interfaces:**
- Consumes: `gameHistoryProvider`(Task 6)
- Produces: `class RoundHistoryScreen extends ConsumerWidget` (`RoundHistoryScreen({required String code})`) — Task 10에서 사용

- [x] **Step 1: 실패하는 테스트 작성**

`test/src/game/round_history_screen_test.dart`:

```dart
import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/game/round_history_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpHistory(
    WidgetTester tester, {
    required FakeFirebaseFirestore firestore,
    required String code,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [firestoreProvider.overrideWithValue(firestore)],
        child: MaterialApp(home: RoundHistoryScreen(code: code)),
      ),
    );
  }

  testWidgets('shows a message when there is no history yet', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpHistory(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    expect(find.text('아직 결과가 없습니다.'), findsOneWidget);
  });

  testWidgets('shows past round results grouped by round', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final gameRepository = GameRepository(firestore: firestore);
    await gameRepository.startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    await gameRepository.resolveRound(code);

    await pumpHistory(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    expect(find.text('라운드 1'), findsOneWidget);
    expect(find.text('방장'), findsOneWidget);
  });
}
```

- [x] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/round_history_screen_test.dart
```

Expected: FAIL (`round_history_screen.dart`가 아직 없어서 컴파일 에러)

- [x] **Step 3: 최소 구현 작성**

`lib/src/game/round_history_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'game_providers.dart';

class RoundHistoryScreen extends ConsumerWidget {
  const RoundHistoryScreen({required this.code, super.key});

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(gameHistoryProvider(code));

    return Scaffold(
      appBar: AppBar(title: const Text('이전 결과 보기')),
      body: historyAsync.when(
        data: (history) {
          if (history.isEmpty) {
            return const Center(child: Text('아직 결과가 없습니다.'));
          }
          return ListView(
            children: [
              for (final round in history) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text(
                    '라운드 ${round.roundIndex}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                for (final entry in round.entries)
                  ListTile(title: Text(entry.nickname), subtitle: Text(entry.missionText)),
              ],
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) {
          debugPrint('RoundHistoryScreen error: $error');
          return Center(child: Text('오류: $error'));
        },
      ),
    );
  }
}
```

- [x] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/round_history_screen_test.dart
```

Expected: PASS (2개 테스트 모두 통과)

- [x] **Step 5: 커밋**

```bash
git add lib/src/game/round_history_screen.dart test/src/game/round_history_screen_test.dart
git commit -m "feat: add RoundHistoryScreen"
```

---

### Task 10: RoomLobbyScreen 연결 (실제 게임 화면 + 권한 변경 + 이전 결과 보기)

**Files:**
- Modify: `lib/src/room/room_lobby_screen.dart`
- Modify: `test/src/room/room_lobby_screen_test.dart`

**Interfaces:**
- Consumes: `CardDrawScreen`(Task 8), `RoundSettingsScreen`(Task 7), `RoundHistoryScreen`(Task 9)
- Produces: 게임 플레이가 실제로 동작하는 `RoomLobbyScreen` — 이 계획의 최종 통합 지점

- [x] **Step 1: 실패하는 테스트 추가/수정**

`test/src/room/room_lobby_screen_test.dart` 상단 import에 추가:

```dart
import 'package:drinking_game/src/game/card_draw_screen.dart';
import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/game/round_history_screen.dart';
import 'package:drinking_game/src/game/round_settings_screen.dart';
```

기존 `testWidgets('host sees the room name, participant list and a start-game button', ...)` 테스트에서 `expect(find.text('게임 시작'), findsOneWidget);` 다음 줄에 추가:

```dart
    expect(find.text('이전 결과 보기'), findsOneWidget);
```

파일 맨 끝, 마지막 `}` (main 함수를 닫는 중괄호) 바로 앞에 다음 3개 테스트를 추가:

```dart

  testWidgets('게임 시작 button is gated on gameSelectorUid, not hostUid', (tester) async {
    final mockUser = MockUser(uid: 'uid-guest', displayName: 'Guest');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
    await repository.delegateGameSelector(code: code, gameSelectorUid: 'uid-guest');

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.text('게임 시작'), findsOneWidget);
  });

  testWidgets('tapping 게임 시작 opens the round settings screen', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);
    await tester.tap(find.text('게임 시작'));
    await tester.pumpAndSettle();

    expect(find.byType(RoundSettingsScreen), findsOneWidget);
  });

  testWidgets('tapping 이전 결과 보기 opens the history screen', (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);
    await tester.tap(find.text('이전 결과 보기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoundHistoryScreen), findsOneWidget);
  });

  testWidgets('playing status shows the real CardDrawScreen instead of a placeholder',
      (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await GameRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.byType(CardDrawScreen), findsOneWidget);
  });
```

- [x] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/room_lobby_screen_test.dart
```

Expected: FAIL (`이전 결과 보기` 텍스트/버튼 없음, `게임 시작`이 `gameSelectorUid` 대신 `isHost` 기준이라 위임 케이스에서 실패, `CardDrawScreen` 대신 placeholder가 렌더링됨)

- [x] **Step 3: RoomLobbyScreen 수정**

`lib/src/room/room_lobby_screen.dart` 상단 import에 추가:

```dart
import '../game/card_draw_screen.dart';
import '../game/round_history_screen.dart';
import '../game/round_settings_screen.dart';
```

`RoomLobbyScreen.build`의 `if (room.status == RoomStatus.playing) { return _PlayingPlaceholder(code: code, isHost: room.isHost(myUid)); }` 부분을 다음으로 교체:

```dart
          if (room.status == RoomStatus.playing) {
            return CardDrawScreen(code: code, isHost: room.isHost(myUid));
          }
```

`_WaitingLobby.build`에서 참가 코드 `Padding`과 `Expanded(child: participantsAsync.when(...))` 사이에 "이전 결과 보기" 버튼을 추가:

```dart
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => RoundHistoryScreen(code: code)),
                );
              },
              child: const Text('이전 결과 보기'),
            ),
          ),
        ),
```

`_WaitingLobby.build`의 버튼 `Row` 안, `if (isHost) ElevatedButton(...'게임 시작'...)` 부분을 다음으로 교체(조건을 `isHost`에서 게임선택자 여부로 변경하고, 직접 `updateStatus`를 호출하는 대신 `RoundSettingsScreen`으로 이동하도록 변경):

```dart
              if (room.gameSelectorUid == myUid)
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => RoundSettingsScreen(code: code)),
                    );
                  },
                  child: const Text('게임 시작'),
                ),
```

`_PlayingPlaceholder` 클래스 전체를 파일에서 삭제한다 (더 이상 사용되지 않음).

- [x] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/room/room_lobby_screen_test.dart
```

Expected: PASS (모든 테스트 통과)

- [x] **Step 5: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 지금까지 작성한 모든 테스트가 PASS

- [x] **Step 6: 정적 분석**

```bash
flutter analyze
```

Expected: 에러 없음 (기존에 있던 info 수준 경고 제외)

- [x] **Step 7: 커밋**

```bash
git add lib/src/room/room_lobby_screen.dart test/src/room/room_lobby_screen_test.dart
git commit -m "feat: wire CardDrawScreen into RoomLobbyScreen, gate game start on gameSelectorUid"
```

---

### Task 11: 수동 검증 (실제 브라우저, 2개 이상 계정)

> ⚠️ 이 작업은 사람이 직접 수행해야 합니다.

**Files:** 없음 (검증 전용)

- [ ] **Step 1: 전체 테스트 & 정적 분석**

```bash
flutter test
flutter analyze
```

- [ ] **Step 2: 웹으로 실행 & 방 만들기**

```bash
flutter run -d chrome
```

호스트 계정으로 방을 만들고, 시크릿 창에서 다른 계정 1~2명을 참가시킨다.

- [ ] **Step 3: 게임 설정/시작 확인**

호스트가 "게임 시작" 클릭 → 설정 화면에 라운드 수 1, 제한시간 20초, 미션 중복 허용이 기본으로 채워져 있는지 확인. 값을 바꿔보고 "시작" 클릭 → 카드 화면으로 전환되는지 확인. 참가자 화면들도 동시에 카드 화면으로 전환되는지 확인.

- [ ] **Step 4: 카드 선택 흐름 확인**

각 참가자가 카드를 하나씩 탭 → 다른 참가자 화면에서 그 카드가 비활성화(잠금 아이콘)로 바뀌는지 확인. 이미 선택된 카드를 탭하면 스낵바가 뜨는지 확인.

- [ ] **Step 5: 제한시간 종료 & 자동배정 확인**

일부러 카드를 안 고른 채로 제한시간을 넘긴다 → 자동으로 남은 카드가 배정되고 전원 결과 화면(닉네임 - 미션 리스트)이 뜨는지 확인.

- [ ] **Step 6: 방장 연결 끊김 대비 확인**

호스트 탭을 닫거나 새로고침한 채로 다음 라운드를 진행해, 8초 정도 후 다른 참가자 화면에서 자동으로 결과가 공개되는지 확인.

- [ ] **Step 7: 다음 라운드 / 대기실 복귀 확인**

라운드 수를 2 이상으로 설정해 테스트 → 결과 화면에서 게임선택자에게 "다음 라운드" 버튼이 보이는지, 다른 참가자에게는 안 보이는지 확인. 마지막 라운드에서는 "대기실로 돌아가기" 버튼으로 바뀌는지, 눌렀을 때 대기실로 복귀하는지 확인.

- [ ] **Step 8: 게임선택자 위임 시나리오 확인**

방장이 다른 참가자에게 게임선택권을 위임한 뒤, 위임받은 사람에게만 "게임 시작"/"다음 라운드" 버튼이 보이는지 확인. 방장에게는 "게임 종료" 버튼이 계속 보이는지 확인.

- [ ] **Step 9: 이전 결과 보기 확인**

대기실에서 "이전 결과 보기"를 눌러 지난 라운드들의 "닉네임 - 미션" 리스트가 라운드별로 표시되는지 확인. 게임을 다시 시작하면 이전 기록이 초기화되는지 확인.

---

## 다음 계획 (범위 밖)

- 방장 커스텀 미션 문구 작성 UI
- 카드 실제 그래픽/애니메이션, 전체 화면 디자인 다듬기
- 다른 카테고리 미니게임(말하기/맞추기, 반응/순발력, 회전/룰렛배정)
