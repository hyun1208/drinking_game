# 미션 선택/추가 & 전원 선택 완료 시 즉시 공개 구현 계획 (Plan 4)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 게임선택자가 게임 시작 전 설정 화면에서 기본 미션 15개 중 원하는 것만 골라 쓰고 직접 새 미션을 추가할 수 있게 하며(추가한 미션은 방에 저장되어 재사용), 참가자 전원이 카드를 다 뽑으면 제한시간이 남아있어도 곧바로 결과가 공개되게 한다.

**Architecture:** `RoomRepository`에 방 단위로 저장되는 `customMissions` 배열 필드와 이를 다루는 메서드를 추가한다. `GameRepository.startGame`이 (선택적) `missionPool` 파라미터를 받아 카드 배정에 사용하고, 그 값을 `game/current` 문서에 함께 저장해 `startNextRound`가 같은 풀을 재사용하게 한다. `RoundSettingsScreen`이 기본 미션 + 방에 저장된 커스텀 미션을 체크박스로 보여주고 새 미션을 추가/삭제할 수 있게 확장된다. `CardDrawScreen`이 카드 전체 선택 완료를 감지해 짧은 유예 후 자동 공개하도록 확장된다.

**Tech Stack:** Flutter, cloud_firestore, flutter_riverpod (기존과 동일, 신규 패키지 없음).

## Global Constraints

- 기본 제공 미션 15개(`defaultMissions`)는 항상 목록에 표시되고 **기본적으로 전부 체크된 채로** 시작한다(지금까지 이 설정 화면의 다른 항목들과 같은 방침). 게임선택자는 원치 않는 항목을 체크 해제할 수 있다.
- 커스텀 미션은 `rooms/{code}` 문서의 `customMissions: List<String>` 필드에 저장되어 **방 단위로 재사용**된다. 방이 삭제되면 문서 자체가 지워지므로 별도 정리가 필요 없다.
- `GameRepository.startGame`의 `missionPool` 파라미터는 **선택적**이다(`List<String>?`, 생략 시 기존처럼 전역 `defaultMissions`를 사용) — 기존에 이 메서드를 호출하던 모든 테스트/코드가 수정 없이 그대로 동작해야 한다. `RoundSettingsScreen`만 실제로 값을 채워서 전달한다.
- `startGame`이 실제 사용한 `missionPool`(기본값이든 커스텀이든)을 `game/current` 문서에 그대로 저장해두고, `startNextRound`는 그 값을 다시 읽어 재사용한다(라운드 도중에는 미션 풀이 바뀌지 않음).
- 체크된 미션이 하나도 없으면 "미션을 하나 이상 선택해주세요."로 막는다(방 이름 빈 값 검증과 같은 패턴).
- **"전원 선택 완료 시 2초 후 공개"는 실제 벽시계 2초가 아니라, 기존에 이미 있는 1초 주기 타이머가 "전원 선택 완료 후 두 번째 틱"에 도달했을 때 발동하는 방식으로 구현한다.** 이유: `DateTime.now()`는 위젯 테스트의 가짜 시계(Timer 스케줄링)와 달리 실제 시계를 반환하므로, "전원 선택 완료 시각 + 2초"를 실시간 `DateTime` 비교로 구현하면 테스트에서 실제로 2초가 지나길 기다려야 한다(Plan 3에서 이미 겪은 문제와 같은 종류). 대신 기존 주기 타이머의 "틱 횟수"로 카운트하면 `tester.pump(Duration)`만으로 테스트가 가능하고, 실사용에서도 대략 1~2초 사이의 체감으로 충분하다(정확히 2.000초일 필요 없음). 반면 제한시간 만료 판정(`roundEndsAt`)은 여러 클라이언트가 공유하는 절대 시각이어야 하므로 지금처럼 `DateTime` 비교를 그대로 유지한다.
- 카드 모델 클래스명은 계속 `GameCard`를 쓴다(Flutter의 `Card` 위젯과 충돌 방지, Plan 3에서 이미 정한 제약).

## File Structure

**Modify:**
- `lib/src/room/room.dart` — `Room`에 `customMissions` 필드 추가
- `lib/src/room/room_repository.dart` — `createRoom`이 `customMissions: []`로 시작, `addCustomMission`/`removeCustomMission` 추가
- `lib/src/game/game_round.dart` — `GameRound`에 `missionPool` 필드 추가
- `lib/src/game/game_repository.dart` — `startGame`/`startNextRound`/`_dealCards`/`_assignMissions`가 `missionPool`을 사용하도록 변경
- `lib/src/game/round_settings_screen.dart` — 미션 선택/추가 UI 추가
- `lib/src/game/card_draw_screen.dart` — 전원 선택 완료 시 조기 공개 로직 추가
- 각 파일에 대응하는 `test/...` 파일들

---

### Task 1: Room.customMissions & RoomRepository 미션 저장/삭제

**Files:**
- Modify: `lib/src/room/room.dart`
- Modify: `lib/src/room/room_repository.dart`
- Modify: `test/src/room/room_test.dart`
- Modify: `test/src/room/room_repository_test.dart`

**Interfaces:**
- Consumes: 없음 (기존 `Room`/`RoomRepository` 확장)
- Produces: `Room.customMissions: List<String>`, `RoomRepository.addCustomMission({required String code, required String missionText})`, `RoomRepository.removeCustomMission({required String code, required String missionText})` — Task 4에서 사용

- [ ] **Step 1: Room 실패하는 테스트 추가**

`test/src/room/room_test.dart`의 `main()` 안, 기존 `group`이 끝나는 `}` 바로 다음에 추가:

```dart

  group('Room.customMissions', () {
    test('fromMap parses customMissions when present', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': null,
        'customMissions': ['깜짝 미션'],
      });

      expect(room.customMissions, ['깜짝 미션']);
    });

    test('fromMap defaults customMissions to an empty list when absent', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': null,
      });

      expect(room.customMissions, isEmpty);
    });
  });
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/room_test.dart
```

Expected: FAIL (`Room`에 `customMissions`가 아직 없어서 컴파일 에러)

- [ ] **Step 3: Room 구현 수정**

`lib/src/room/room.dart`의 생성자와 필드 목록에 `customMissions`를 추가하고, `fromMap`에서 파싱하도록 수정한다. 전체 파일을 다음으로 교체:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

enum RoomStatus { waiting, playing, ended }

class Room {
  const Room({
    required this.code,
    required this.hostUid,
    required this.roomName,
    required this.status,
    required this.selectedGameType,
    required this.gameSelectorUid,
    required this.createdAt,
    required this.lastActivityAt,
    required this.totalRounds,
    required this.pickTimeLimitSec,
    required this.hasPassword,
    required this.customMissions,
  });

  final String code;
  final String hostUid;
  final String roomName;
  final RoomStatus status;
  final String selectedGameType;
  final String gameSelectorUid;
  final DateTime createdAt;
  final DateTime lastActivityAt;
  final int totalRounds;
  final int pickTimeLimitSec;
  final bool hasPassword;
  final List<String> customMissions;

  bool isHost(String uid) => hostUid == uid;

  factory Room.fromMap(String code, Map<String, dynamic> map) {
    final roundSettings = map['roundSettings'] as Map<String, dynamic>;
    final password = map['password'] as String?;
    return Room(
      code: code,
      hostUid: map['hostUid'] as String,
      roomName: map['roomName'] as String,
      status: RoomStatus.values.byName(map['status'] as String),
      selectedGameType: map['selectedGameType'] as String,
      gameSelectorUid: map['gameSelectorUid'] as String,
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      lastActivityAt: (map['lastActivityAt'] as Timestamp).toDate(),
      totalRounds: roundSettings['totalRounds'] as int,
      pickTimeLimitSec: roundSettings['pickTimeLimitSec'] as int,
      hasPassword: password != null && password.isNotEmpty,
      customMissions: (map['customMissions'] as List<dynamic>?)?.cast<String>() ?? [],
    );
  }
}
```

- [ ] **Step 4: Room 테스트 통과 확인**

```bash
flutter test test/src/room/room_test.dart
```

Expected: PASS (기존 테스트 포함 전체 통과)

- [ ] **Step 5: RoomRepository 실패하는 테스트 추가/수정**

`test/src/room/room_repository_test.dart`에서 `test('createRoom creates a room document and adds the host as a participant', ...)` 안의 `expect(roomSnapshot.get('password'), isNull);` 바로 다음 줄에 추가:

```dart
      expect(roomSnapshot.get('customMissions'), <String>[]);
```

그리고 같은 파일의 `main()` 안, 첫 번째 `group`이 끝나는 `}` 바로 다음에 추가:

```dart

  group('RoomRepository custom missions', () {
    test('addCustomMission adds a mission and removeCustomMission removes it', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );

      await repository.addCustomMission(code: code, missionText: '깜짝 미션');

      var roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('customMissions'), ['깜짝 미션']);

      await repository.removeCustomMission(code: code, missionText: '깜짝 미션');

      roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('customMissions'), isEmpty);
    });
  });
```

- [ ] **Step 6: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/room_repository_test.dart
```

Expected: FAIL (`customMissions` 필드가 아직 없고, `addCustomMission`/`removeCustomMission`이 아직 없어서 실패)

- [ ] **Step 7: RoomRepository 구현 수정**

`lib/src/room/room_repository.dart`의 `createRoom` 메서드 안, `batch.set(roomRef, {...})` 맵에 `'password': password,` 바로 다음 줄에 추가:

```dart
      'customMissions': <String>[],
```

그리고 클래스의 `deleteRoom` 메서드 바로 다음(클래스 닫는 `}` 이전)에 추가:

```dart

  Future<void> addCustomMission({required String code, required String missionText}) async {
    await _rooms.doc(code).update({
      'customMissions': FieldValue.arrayUnion([missionText]),
    });
  }

  Future<void> removeCustomMission({required String code, required String missionText}) async {
    await _rooms.doc(code).update({
      'customMissions': FieldValue.arrayRemove([missionText]),
    });
  }
```

- [ ] **Step 8: 테스트 통과 확인**

```bash
flutter test test/src/room/room_repository_test.dart
```

Expected: PASS (기존 테스트 포함 전체 통과)

- [ ] **Step 9: 커밋**

```bash
git add lib/src/room/room.dart lib/src/room/room_repository.dart test/src/room/room_test.dart test/src/room/room_repository_test.dart
git commit -m "feat: add customMissions field and add/removeCustomMission to RoomRepository"
```

---

### Task 2: GameRound.missionPool

**Files:**
- Modify: `lib/src/game/game_round.dart`
- Modify: `test/src/game/game_round_test.dart`

**Interfaces:**
- Consumes: 없음 (기존 `GameRound` 확장)
- Produces: `GameRound.missionPool: List<String>` — Task 3, 5에서 사용

- [ ] **Step 1: 실패하는 테스트 수정**

`test/src/game/game_round_test.dart`의 두 테스트 각각에서, `GameRound.fromMap({...})`에 전달하는 맵에 `'roundEndsAt': Timestamp.fromDate(...)` 바로 다음 줄에 추가:

```dart
        'missionPool': ['한 잔 마시기'],
```

(즉 첫 번째 테스트 `fromMap parses a Firestore document map into a GameRound`와 두 번째 테스트 `fromMap parses the revealed phase` 양쪽 맵에 모두 이 줄을 추가한다.)

그리고 첫 번째 테스트의 마지막 `expect` 다음 줄에 추가:

```dart
    expect(round.missionPool, ['한 잔 마시기']);
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_round_test.dart
```

Expected: FAIL (`GameRound`에 `missionPool`이 아직 없어서 컴파일 에러)

- [ ] **Step 3: GameRound 구현 수정**

`lib/src/game/game_round.dart` 전체를 다음으로 교체:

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
    required this.missionPool,
  });

  final String gameType;
  final int roundIndex;
  final int totalRounds;
  final int pickTimeLimitSec;
  final bool allowDuplicateMissions;
  final GamePhase phase;
  final DateTime roundEndsAt;
  final List<String> missionPool;

  factory GameRound.fromMap(Map<String, dynamic> map) {
    return GameRound(
      gameType: map['gameType'] as String,
      roundIndex: map['roundIndex'] as int,
      totalRounds: map['totalRounds'] as int,
      pickTimeLimitSec: map['pickTimeLimitSec'] as int,
      allowDuplicateMissions: map['allowDuplicateMissions'] as bool,
      phase: GamePhase.values.byName(map['phase'] as String),
      roundEndsAt: (map['roundEndsAt'] as Timestamp).toDate(),
      missionPool: (map['missionPool'] as List<dynamic>).cast<String>(),
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/game_round_test.dart
```

Expected: PASS (2개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/game/game_round.dart test/src/game/game_round_test.dart
git commit -m "feat: add missionPool field to GameRound"
```

---

### Task 3: GameRepository — missionPool을 카드 배정/다음 라운드에 사용

**Files:**
- Modify: `lib/src/game/game_repository.dart`
- Modify: `test/src/game/game_repository_test.dart`

**Interfaces:**
- Consumes: `GameRound.missionPool`(Task 2), `defaultMissions`/`noMissionText`(기존, Plan 3)
- Produces: `GameRepository.startGame(..., {List<String>? missionPool})` — Task 4에서 사용. `startNextRound`가 원래 게임의 `missionPool`을 재사용.

- [ ] **Step 1: 실패하는 테스트 추가**

`test/src/game/game_repository_test.dart`의 `main()` 안, 마지막 `group`이 끝나는 `}` 바로 다음(파일 끝, `main()`을 닫는 `}` 이전)에 추가:

```dart

  group('GameRepository missionPool', () {
    test('startGame uses the given missionPool instead of the default list', () async {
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
        missionPool: ['커스텀 미션 A'],
      );

      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      for (final card in cardsSnapshot.docs) {
        expect(card.get('missionText'), '커스텀 미션 A');
      }
      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('missionPool'), ['커스텀 미션 A']);
    });

    test('startGame falls back to the default mission list when missionPool is omitted', () async {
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

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('missionPool'), defaultMissions);
    });

    test('startNextRound reuses the original missionPool', () async {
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
        missionPool: ['커스텀 미션 A'],
      );
      await repository.resolveRound(code);

      await repository.startNextRound(code);

      final cardsSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('cards')
          .get();
      for (final card in cardsSnapshot.docs) {
        expect(card.get('missionText'), '커스텀 미션 A');
      }
    });
  });
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_repository_test.dart
```

Expected: FAIL (`startGame`이 아직 `missionPool` 파라미터를 받지 않아 컴파일 에러, 또는 카드가 여전히 전역 `defaultMissions`를 써서 값 불일치)

- [ ] **Step 3: GameRepository 구현 수정**

`lib/src/game/game_repository.dart`의 `_assignMissions` 메서드를 다음으로 교체:

```dart
  List<String> _assignMissions({
    required int participantCount,
    required bool allowDuplicateMissions,
    required List<String> missionPool,
  }) {
    if (allowDuplicateMissions) {
      return [
        for (var i = 0; i < participantCount; i++)
          missionPool[_random.nextInt(missionPool.length)],
      ];
    }

    final shuffled = List<String>.from(missionPool)..shuffle(_random);
    final uniqueCount = participantCount < shuffled.length ? participantCount : shuffled.length;
    final missions = shuffled.take(uniqueCount).toList();
    for (var i = uniqueCount; i < participantCount; i++) {
      missions.add(noMissionText);
    }
    missions.shuffle(_random);
    return missions;
  }
```

`_dealCards` 메서드를 다음으로 교체:

```dart
  Future<void> _dealCards({
    required String code,
    required List<String> participantUids,
    required bool allowDuplicateMissions,
    required List<String> missionPool,
  }) async {
    await _clearCollection(_cardsRef(code));
    final missions = _assignMissions(
      participantCount: participantUids.length,
      allowDuplicateMissions: allowDuplicateMissions,
      missionPool: missionPool,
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
```

`startGame` 메서드를 다음으로 교체:

```dart
  Future<void> startGame({
    required String code,
    required int totalRounds,
    required int pickTimeLimitSec,
    required bool allowDuplicateMissions,
    List<String>? missionPool,
  }) async {
    final pool = missionPool ?? defaultMissions;
    final participantsSnapshot = await _roomRef(code).collection('participants').get();
    final participantUids = participantsSnapshot.docs.map((d) => d.id).toList();

    await _clearCollection(_historyRef(code));

    await _dealCards(
      code: code,
      participantUids: participantUids,
      allowDuplicateMissions: allowDuplicateMissions,
      missionPool: pool,
    );

    final batch = _firestore.batch();
    batch.set(_gameRef(code), {
      'gameType': 'cardDraw',
      'roundIndex': 1,
      'totalRounds': totalRounds,
      'pickTimeLimitSec': pickTimeLimitSec,
      'allowDuplicateMissions': allowDuplicateMissions,
      'missionPool': pool,
      'phase': GamePhase.picking.name,
      'roundEndsAt':
          Timestamp.fromDate(DateTime.now().add(Duration(seconds: pickTimeLimitSec))),
    });
    batch.update(_roomRef(code), {'status': RoomStatus.playing.name});
    await batch.commit();
  }
```

`startNextRound` 메서드를 다음으로 교체:

```dart
  Future<void> startNextRound(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    final gameData = gameSnapshot.data()!;
    final nextRoundIndex = (gameData['roundIndex'] as int) + 1;
    final pickTimeLimitSec = gameData['pickTimeLimitSec'] as int;
    final allowDuplicateMissions = gameData['allowDuplicateMissions'] as bool;
    final missionPool = (gameData['missionPool'] as List<dynamic>).cast<String>();

    final participantsSnapshot = await _roomRef(code).collection('participants').get();
    final participantUids = participantsSnapshot.docs.map((d) => d.id).toList();

    await _dealCards(
      code: code,
      participantUids: participantUids,
      allowDuplicateMissions: allowDuplicateMissions,
      missionPool: missionPool,
    );

    await _gameRef(code).update({
      'roundIndex': nextRoundIndex,
      'phase': GamePhase.picking.name,
      'roundEndsAt':
          Timestamp.fromDate(DateTime.now().add(Duration(seconds: pickTimeLimitSec))),
    });
  }
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/game_repository_test.dart
```

Expected: PASS (기존 테스트 전부 + 새 3개 테스트 통과 — 기존 `startGame` 호출부들은 `missionPool`을 안 넘겨도 그대로 동작해야 한다)

- [ ] **Step 5: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 다른 파일(예: `card_draw_screen_test.dart`, `round_history_screen_test.dart`, `room_lobby_screen_test.dart` 등)에서 `startGame`을 `missionPool` 없이 호출하는 기존 테스트들도 전부 그대로 통과해야 한다(선택적 파라미터라 하위 호환).

- [ ] **Step 6: 커밋**

```bash
git add lib/src/game/game_repository.dart test/src/game/game_repository_test.dart
git commit -m "feat: thread an optional missionPool through GameRepository"
```

---

### Task 4: RoundSettingsScreen — 미션 선택/추가 UI

**Files:**
- Modify: `lib/src/game/round_settings_screen.dart`
- Modify: `test/src/game/round_settings_screen_test.dart`

**Interfaces:**
- Consumes: `roomProvider`(`lib/src/room/room_providers.dart`), `roomRepositoryProvider`, `defaultMissions`(Task 1~3에서 준비된 것들)
- Produces: 미션 선택/추가/삭제가 가능한 `RoundSettingsScreen` — 이 계획의 최종 통합 지점 중 하나 (Task 5와 독립적)

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/game/round_settings_screen_test.dart` 전체를 다음으로 교체:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/default_missions.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_providers.dart';
import 'package:drinking_game/src/game/round_settings_screen.dart';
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

  testWidgets('all default missions start checked and are all sent to startGame', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    for (final mission in defaultMissions) {
      final tile = tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, mission),
      );
      expect(tile.value, isTrue);
    }

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    final missionPool = (gameSnapshot.get('missionPool') as List<dynamic>).cast<String>();
    expect(missionPool.toSet(), defaultMissions.toSet());
  });

  testWidgets('unchecking a mission excludes it from the mission pool', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    final excluded = defaultMissions.first;
    await tester.tap(find.widgetWithText(CheckboxListTile, excluded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    final missionPool = (gameSnapshot.get('missionPool') as List<dynamic>).cast<String>();
    expect(missionPool, isNot(contains(excluded)));
  });

  testWidgets('adding a custom mission saves it to the room and includes it checked',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '새 미션 문구'), '깜짝 미션');
    await tester.tap(find.text('추가'));
    await tester.pumpAndSettle();

    expect(find.text('깜짝 미션'), findsOneWidget);
    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('customMissions'), ['깜짝 미션']);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    final missionPool = (gameSnapshot.get('missionPool') as List<dynamic>).cast<String>();
    expect(missionPool, contains('깜짝 미션'));
  });

  testWidgets('removing a custom mission deletes it from the room and the checklist',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.addCustomMission(code: code, missionText: '깜짝 미션');

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    expect(find.text('깜짝 미션'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(find.text('깜짝 미션'), findsNothing);
    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('customMissions'), isEmpty);
  });

  testWidgets('shows an error when no missions are selected', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    for (final mission in defaultMissions) {
      await tester.tap(find.widgetWithText(CheckboxListTile, mission));
      await tester.pump();
    }

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.text('미션을 하나 이상 선택해주세요.'), findsOneWidget);
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/round_settings_screen_test.dart
```

Expected: FAIL (미션 선택 UI가 아직 없음)

- [ ] **Step 3: RoundSettingsScreen 구현 수정**

`lib/src/game/round_settings_screen.dart` 전체를 다음으로 교체:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_providers.dart';
import 'default_missions.dart';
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
  String? _errorMessage;
  final _customMissionController = TextEditingController();
  final Set<String> _selectedMissions = {};
  bool _selectionInitialized = false;

  @override
  void dispose() {
    _customMissionController.dispose();
    super.dispose();
  }

  void _ensureSelectionInitialized(List<String> customMissions) {
    if (_selectionInitialized) return;
    _selectedMissions
      ..addAll(defaultMissions)
      ..addAll(customMissions);
    _selectionInitialized = true;
  }

  Future<void> _addCustomMission() async {
    final text = _customMissionController.text.trim();
    if (text.isEmpty) return;
    await ref.read(roomRepositoryProvider).addCustomMission(code: widget.code, missionText: text);
    setState(() {
      _selectedMissions.add(text);
      _customMissionController.clear();
    });
  }

  Future<void> _removeCustomMission(String text) async {
    await ref
        .read(roomRepositoryProvider)
        .removeCustomMission(code: widget.code, missionText: text);
    setState(() {
      _selectedMissions.remove(text);
    });
  }

  Future<void> _start() async {
    if (_selectedMissions.isEmpty) {
      setState(() => _errorMessage = '미션을 하나 이상 선택해주세요.');
      return;
    }
    setState(() {
      _isStarting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(gameRepositoryProvider).startGame(
            code: widget.code,
            totalRounds: _totalRounds,
            pickTimeLimitSec: _pickTimeLimitSec,
            allowDuplicateMissions: _allowDuplicateMissions,
            missionPool: _selectedMissions.toList(),
          );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      debugPrint('RoundSettingsScreen startGame error: $e');
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomProvider(widget.code)).value;
    final customMissions = room?.customMissions ?? const <String>[];
    _ensureSelectionInitialized(customMissions);
    final allMissions = [...defaultMissions, ...customMissions];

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
            const Align(alignment: Alignment.centerLeft, child: Text('미션 선택')),
            Expanded(
              child: ListView(
                children: [
                  for (final mission in allMissions)
                    CheckboxListTile(
                      value: _selectedMissions.contains(mission),
                      onChanged: (checked) => setState(() {
                        if (checked ?? false) {
                          _selectedMissions.add(mission);
                        } else {
                          _selectedMissions.remove(mission);
                        }
                      }),
                      title: Text(mission),
                      secondary: customMissions.contains(mission)
                          ? IconButton(
                              icon: const Icon(Icons.close),
                              tooltip: '삭제',
                              onPressed: () => _removeCustomMission(mission),
                            )
                          : null,
                    ),
                ],
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _customMissionController,
                    decoration: const InputDecoration(labelText: '새 미션 문구'),
                  ),
                ),
                TextButton(
                  onPressed: _addCustomMission,
                  child: const Text('추가'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (_isStarting)
              const CircularProgressIndicator()
            else
              ElevatedButton(onPressed: _start, child: const Text('시작')),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/round_settings_screen_test.dart
```

Expected: PASS (8개 테스트 모두 통과)

- [ ] **Step 5: 커밋**

```bash
git add lib/src/game/round_settings_screen.dart test/src/game/round_settings_screen_test.dart
git commit -m "feat: add mission selection/add/remove UI to RoundSettingsScreen"
```

---

### Task 5: CardDrawScreen — 전원 선택 완료 시 조기 공개

**Files:**
- Modify: `lib/src/game/card_draw_screen.dart`
- Modify: `test/src/game/card_draw_screen_test.dart`

**Interfaces:**
- Consumes: `gameCardsProvider`, `gameRepositoryProvider`(기존, Plan 3)
- Produces: 전원이 카드를 다 뽑으면 제한시간과 무관하게 곧 공개되는 `CardDrawScreen`

- [ ] **Step 1: 실패하는 테스트 추가**

`test/src/game/card_draw_screen_test.dart`의 `main()` 안, 마지막 테스트가 끝나는 `}` 바로 다음(파일 끝, `main()`을 닫는 `}` 이전)에 추가:

```dart

  testWidgets(
      'reveals shortly after every participant has picked, even with plenty of time remaining',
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
      pickTimeLimitSec: 30,
      allowDuplicateMissions: true,
    );
    final cardsSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .collection('cards')
        .get();
    await gameRepository.pickCard(code: code, cardId: cardsSnapshot.docs.first.id, uid: 'uid-host');

    await pumpCardDraw(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code, isHost: true);

    expect(find.text('모두 선택했습니다! 2초 후 결과를 공개합니다...'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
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
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/card_draw_screen_test.dart
```

Expected: FAIL ("모두 선택했습니다..." 문구가 아직 없고, 전원 선택 완료 후에도 시간이 안 지나 `phase`가 그대로 `picking`)

- [ ] **Step 3: CardDrawScreen 구현 수정**

`lib/src/game/card_draw_screen.dart` 상단 import에 추가:

```dart
import 'card.dart';
```

`_CardDrawScreenState` 클래스를 다음으로 교체:

```dart
class _CardDrawScreenState extends ConsumerState<CardDrawScreen> {
  Timer? _resolveTimer;
  bool _resolveAttempted = false;
  int? _ticksSinceAllPicked;

  @override
  void dispose() {
    _resolveTimer?.cancel();
    super.dispose();
  }

  void _scheduleResolveCheck(GameRound round) {
    _resolveTimer?.cancel();
    _resolveAttempted = false;
    _ticksSinceAllPicked = null;
    _resolveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_resolveAttempted) return;

      if (_ticksSinceAllPicked != null) {
        _ticksSinceAllPicked = _ticksSinceAllPicked! + 1;
        if (_ticksSinceAllPicked! >= 2) {
          _resolveAttempted = true;
          ref.read(gameRepositoryProvider).resolveRound(widget.code);
          return;
        }
      }

      final now = DateTime.now();
      if (now.isBefore(round.roundEndsAt)) return;
      final graceDeadline = round.roundEndsAt.add(const Duration(seconds: 8));
      final shouldAttempt = widget.isHost || now.isAfter(graceDeadline);
      if (shouldAttempt) {
        _resolveAttempted = true;
        ref.read(gameRepositoryProvider).resolveRound(widget.code);
      }
    });
  }

  void _onCardsUpdated(List<GameCard> cards) {
    final allPicked = cards.isNotEmpty && cards.every((card) => card.pickedByUid != null);
    if (allPicked) {
      _ticksSinceAllPicked ??= 0;
    } else {
      _ticksSinceAllPicked = null;
    }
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

    ref.listen(gameCardsProvider(widget.code), (previous, next) {
      final cards = next.value;
      if (cards != null) {
        _onCardsUpdated(cards);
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
```

`_PickingViewState.build`를 다음으로 교체(카드 로딩/에러 상태는 그대로 유지하고, 헤더 문구만 전원 선택 여부에 따라 바뀌도록 함):

```dart
  @override
  Widget build(BuildContext context) {
    final cardsAsync = ref.watch(gameCardsProvider(widget.code));
    final remaining = widget.round.roundEndsAt.difference(DateTime.now()).inSeconds;
    final cards = cardsAsync.valueOrNull ?? const <GameCard>[];
    final allPicked = cards.isNotEmpty && cards.every((card) => card.pickedByUid != null);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            allPicked
                ? '모두 선택했습니다! 2초 후 결과를 공개합니다...'
                : '남은 시간: ${remaining > 0 ? remaining : 0}초',
          ),
        ),
        Expanded(
          child: cardsAsync.when(
            data: (cards) => GridView.count(
              crossAxisCount: 3,
              padding: const EdgeInsets.all(16),
              children: [
                for (final card in cards)
                  GestureDetector(
                    onTap: () async {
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
                    },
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
```

(`_PickingViewState`의 나머지 부분 — `_ticker`를 이용한 매초 `setState` 갱신 — 은 그대로 둔다.)

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/card_draw_screen_test.dart
```

Expected: PASS (기존 6개 + 새 1개, 총 7개 테스트 통과)

- [ ] **Step 5: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 6: 정적 분석**

```bash
flutter analyze
```

Expected: 에러 없음 (기존 info 수준 경고 제외)

- [ ] **Step 7: 커밋**

```bash
git add lib/src/game/card_draw_screen.dart test/src/game/card_draw_screen_test.dart
git commit -m "feat: reveal shortly after every participant has picked, independent of the timer"
```

---

### Task 6: 수동 검증 (실제 브라우저)

> ⚠️ 이 작업은 사람이 직접 수행해야 합니다.

**Files:** 없음 (검증 전용)

- [ ] **Step 1: 전체 테스트 & 정적 분석**

```bash
flutter test
flutter analyze
```

- [ ] **Step 2: 미션 선택/추가 확인**

방을 만들고 게임 시작 → 설정 화면에서 기본 미션 15개가 전부 체크된 채로 보이는지 확인. 몇 개 체크 해제 → 새 미션 문구를 입력하고 "추가" → 목록 맨 아래 체크된 채로 나타나는지 확인. 삭제(X) 아이콘으로 지워지는지 확인. 게임을 시작하고 카드 결과에 체크한 미션들만 나오는지 확인.

- [ ] **Step 3: 커스텀 미션 재사용 확인**

방금 추가한 커스텀 미션이 남아있는 상태로 게임을 한 번 끝내고, 같은 방에서 다시 "게임 시작"을 눌렀을 때 설정 화면에 그 커스텀 미션이 여전히 목록에 있는지 확인.

- [ ] **Step 4: 미션 전체 해제 검증 확인**

설정 화면에서 모든 미션 체크를 해제하고 "시작"을 누르면 에러 메시지가 뜨는지 확인.

- [ ] **Step 5: 전원 선택 완료 시 조기 공개 확인**

라운드 제한시간을 30초 정도로 넉넉히 설정하고 게임 시작 → 참가자 전원(2명 이상 테스트 권장)이 카드를 빠르게 다 뽑으면, 30초를 기다리지 않고 2초 정도 후 자동으로 결과가 공개되는지 확인.

---

## 다음 계획 (범위 밖)

- 카드 실제 그래픽/애니메이션, 화면 디자인 다듬기
- 다른 미니게임 카테고리(말하기/맞추기, 반응/순발력, 회전/룰렛배정)
