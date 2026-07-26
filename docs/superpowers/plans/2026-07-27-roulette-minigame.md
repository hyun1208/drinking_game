# 룰렛 게임 구현 계획 (Plan 6)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** "회전·룰렛배정" 분류에 "룰렛" 게임을 추가한다. 게임선택자가 "돌리기"를 누르면 참가자 중 한 명이 무작위로 뽑히고, 모드(사람 뽑기/사람+미션 뽑기)에 따라 고정 벌칙 문구 또는 무작위 미션을 받는다.

**Architecture:** 카드뽑기(Plan 3)와 나란히 존재하는 `RouletteRepository`가 같은 `rooms/{code}/game/current` 문서 경로(`gameType` 필드로 구분)와 `history` 서브컬렉션(카드뽑기와 완전히 같은 형식이라 그대로 재사용)을 쓴다. 미션 선택 UI는 `RoundSettingsScreen`에서 `MissionChecklist` 공통 위젯으로 추출해 룰렛 설정 화면과 공유한다. `RoomLobbyScreen`과 `GameTypeScreen`은 지금까지 게임이 하나뿐이라 무조건 카드뽑기 화면으로 보내던 것을, 실제 게임 종류를 보고 분기하도록 고친다.

**Tech Stack:** Flutter, flutter_riverpod, cloud_firestore (기존과 동일, 신규 패키지 없음).

## Global Constraints

- "룰렛" 게임 종류의 id는 `'roulette'`(카드뽑기의 `gameType`이 `'cardDraw'`인 것과 대응).
- 두 모드: `personOnly`(참가자 한 명을 뽑고 고정 문구 `"당첨! 한 잔 마시기"`를 부여), `personAndMission`(참가자 한 명 + 미션 문구 하나를 각각 무작위로 뽑음 — 미션 목록은 카드뽑기와 완전히 같은 기본 15개 + 방의 커스텀 미션).
- 룰렛에는 "회전 애니메이션"이 없다 — 게임선택자가 "돌리기"를 누르면 결과가 Firestore에 즉시 기록되지만, 모든 클라이언트 화면에는 "두구두구두구..." 문구가 (기존 1초 주기 타이머 2틱만큼, 즉 카드뽑기의 조기공개 로직과 같은 방식으로) 표시된 뒤 결과가 공개된다. 실제 벽시계 2초를 기다리지 않고 `tester.pump(Duration)`만으로 테스트 가능해야 한다는 뜻이다.
- 라운드 결과는 카드뽑기와 **완전히 같은** `history` 서브컬렉션 형식(`{roundIndex, results: [{uid, nickname, missionText}], completedAt}`)을 그대로 쓴다 — `RoundResult`/`MissionEntry`/`RoundHistoryScreen`은 이 계획에서 전혀 수정하지 않는다.
- `Room.selectedGameType`을 이제부터 실제로 갱신한다 — `GameRepository.startGame`은 `'cardDraw'`를, `RouletteRepository.startGame`은 `'roulette'`을 방 문서에 쓴다. `RoomLobbyScreen`은 `room.status == playing`일 때 이 필드 하나만으로 어느 게임 화면을 보여줄지 결정한다(별도의 `game/current.gameType`을 읽는 새 스트림을 만들지 않는다 — 두 개의 서로 다른 스트림이 다른 타이밍에 도착하면서 화면이 잠깐 잘못 전환되는 경합을 피하기 위함).
- 미션이 하나도 선택되지 않은 채로 `personAndMission` 모드에서 시작하면 카드뽑기와 동일한 문구("미션을 하나 이상 선택해주세요.")로 막는다. `personOnly` 모드에는 미션 선택 자체가 없으므로 이 검증이 적용되지 않는다.

## File Structure

**Create:**
- `lib/src/game/mission_checklist.dart` — 미션 체크리스트 공통 위젯(카드뽑기 설정 화면에서 추출)
- `lib/src/game/roulette_round.dart` — `RouletteMode`, `RoulettePhase` enum과 `RouletteRound` 모델
- `lib/src/game/roulette_repository.dart` — `RouletteRepository`
- `lib/src/game/roulette_providers.dart` — `rouletteRepositoryProvider`, `rouletteRoundProvider`
- `lib/src/game/roulette_settings_screen.dart` — 룰렛 설정 화면
- `lib/src/game/roulette_screen.dart` — 룰렛 실시간 게임 화면
- 각각의 테스트 파일

**Modify:**
- `lib/src/game/round_settings_screen.dart` — 미션 선택 UI를 `MissionChecklist` 호출로 교체
- `lib/src/game/game_catalog.dart` — "회전·룰렛배정" 분류에 실제 게임 종류 추가
- `lib/src/game/game_type_screen.dart` — 게임 종류별로 올바른 설정 화면으로 분기
- `lib/src/game/game_repository.dart` — `startGame`이 `selectedGameType: 'cardDraw'`도 함께 씀
- `lib/src/room/room_lobby_screen.dart` — `room.selectedGameType`을 보고 `CardDrawScreen`/`RouletteScreen` 분기
- 각 파일에 대응하는 `test/...` 파일들

---

### Task 1: MissionChecklist 공통 위젯 추출

이 태스크는 순수 리팩터링이다(동작 변화 없음) — 새 테스트를 작성하는 대신, 기존 `round_settings_screen_test.dart`의 10개 테스트가 리팩터링 후에도 전부 그대로 통과하는 것으로 검증한다.

**Files:**
- Create: `lib/src/game/mission_checklist.dart`
- Modify: `lib/src/game/round_settings_screen.dart`

**Interfaces:**
- Consumes: 없음
- Produces: `MissionChecklist({required allMissions, required customMissions, required selectedMissions, required onToggle, required onSelectAll, required onDeselectAll, required onRemoveCustomMission, required customMissionController, required onAddCustomMission})` — Task 3(`RouletteSettingsScreen`)에서 사용

- [ ] **Step 1: MissionChecklist 위젯 작성**

`lib/src/game/mission_checklist.dart` 전체를 다음으로 작성:

```dart
import 'package:flutter/material.dart';

class MissionChecklist extends StatelessWidget {
  const MissionChecklist({
    required this.allMissions,
    required this.customMissions,
    required this.selectedMissions,
    required this.onToggle,
    required this.onSelectAll,
    required this.onDeselectAll,
    required this.onRemoveCustomMission,
    required this.customMissionController,
    required this.onAddCustomMission,
    super.key,
  });

  final List<String> allMissions;
  final List<String> customMissions;
  final Set<String> selectedMissions;
  final void Function(String mission, bool checked) onToggle;
  final VoidCallback onSelectAll;
  final VoidCallback onDeselectAll;
  final void Function(String mission) onRemoveCustomMission;
  final TextEditingController customMissionController;
  final VoidCallback onAddCustomMission;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            const Text('미션 선택'),
            const Spacer(),
            TextButton(onPressed: onSelectAll, child: const Text('전체 선택')),
            TextButton(onPressed: onDeselectAll, child: const Text('전체 취소')),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            // A plain (non-lazily-virtualized) Column is used instead of a
            // ListView so every mission tile is always built, regardless of
            // scroll position -- widget finders can locate any of them.
            child: Column(
              children: [
                for (final mission in allMissions)
                  CheckboxListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    value: selectedMissions.contains(mission),
                    onChanged: (checked) => onToggle(mission, checked ?? false),
                    title: Text(mission),
                    secondary: customMissions.contains(mission)
                        ? IconButton(
                            icon: const Icon(Icons.close),
                            tooltip: '삭제',
                            onPressed: () => onRemoveCustomMission(mission),
                          )
                        : null,
                  ),
              ],
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: customMissionController,
                decoration: const InputDecoration(labelText: '새 미션 문구'),
              ),
            ),
            TextButton(onPressed: onAddCustomMission, child: const Text('추가')),
          ],
        ),
      ],
    );
  }
}
```

- [ ] **Step 2: RoundSettingsScreen이 MissionChecklist를 쓰도록 수정**

`lib/src/game/round_settings_screen.dart` 상단 import에 추가:

```dart
import 'mission_checklist.dart';
```

다음 블록을 (미션 선택 Row + Expanded(체크리스트) + 추가 Row, 총 3개의 최상위 자식):

```dart
            Row(
              children: [
                const Text('미션 선택'),
                const Spacer(),
                TextButton(
                  onPressed: () => setState(() => _selectedMissions.addAll(allMissions)),
                  child: const Text('전체 선택'),
                ),
                TextButton(
                  onPressed: () => setState(() => _selectedMissions.clear()),
                  child: const Text('전체 취소'),
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                // A plain (non-lazily-virtualized) Column is used instead of a
                // ListView so every mission tile is always built, regardless of
                // scroll position -- widget finders can locate any of them.
                child: Column(
                  children: [
                    for (final mission in allMissions)
                      CheckboxListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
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
```

다음 한 블록으로 교체:

```dart
            Expanded(
              child: MissionChecklist(
                allMissions: allMissions,
                customMissions: customMissions,
                selectedMissions: _selectedMissions,
                onToggle: (mission, checked) => setState(() {
                  if (checked) {
                    _selectedMissions.add(mission);
                  } else {
                    _selectedMissions.remove(mission);
                  }
                }),
                onSelectAll: () => setState(() => _selectedMissions.addAll(allMissions)),
                onDeselectAll: () => setState(() => _selectedMissions.clear()),
                onRemoveCustomMission: _removeCustomMission,
                customMissionController: _customMissionController,
                onAddCustomMission: _addCustomMission,
              ),
            ),
```

- [ ] **Step 3: 기존 테스트가 전부 그대로 통과하는지 확인**

```bash
flutter test test/src/game/round_settings_screen_test.dart
```

Expected: PASS (기존 10개 테스트 전부 — 리팩터링이므로 동작 변화가 없어야 한다)

- [ ] **Step 4: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 5: 커밋**

```bash
git add lib/src/game/mission_checklist.dart lib/src/game/round_settings_screen.dart
git commit -m "refactor: extract MissionChecklist as a shared widget from RoundSettingsScreen"
```

---

### Task 2: RouletteRound 모델 + RouletteRepository

**Files:**
- Create: `lib/src/game/roulette_round.dart`
- Create: `lib/src/game/roulette_repository.dart`
- Create: `lib/src/game/roulette_providers.dart`
- Test: `test/src/game/roulette_repository_test.dart`

**Interfaces:**
- Consumes: `defaultMissions`(기존), `RoomStatus`(기존, `../room/room.dart`)
- Produces: `RouletteMode { personOnly, personAndMission }`, `RoulettePhase { idle, revealed }`, `RouletteRound`, `personOnlyPenaltyText`, `RouletteRepository.startGame/spin/startNextRound/watchRouletteRound`, `rouletteRepositoryProvider`, `rouletteRoundProvider` — Task 3, 4에서 사용

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/game/roulette_repository_test.dart` 전체를 다음으로 작성:

```dart
import 'package:drinking_game/src/game/default_missions.dart';
import 'package:drinking_game/src/game/roulette_repository.dart';
import 'package:drinking_game/src/game/roulette_round.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('startGame creates a game/current document and sets the room to playing', () async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = RouletteRepository(firestore: firestore);

    await repository.startGame(code: code, totalRounds: 3, mode: RouletteMode.personOnly);

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('gameType'), 'roulette');
    expect(gameSnapshot.get('mode'), 'personOnly');
    expect(gameSnapshot.get('roundIndex'), 1);
    expect(gameSnapshot.get('totalRounds'), 3);
    expect(gameSnapshot.get('phase'), 'idle');
    expect(gameSnapshot.get('missionPool'), defaultMissions);

    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('status'), 'playing');
    expect(roomSnapshot.get('selectedGameType'), 'roulette');
  });

  test('spin in personOnly mode picks a participant and assigns the fixed penalty text',
      () async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = RouletteRepository(firestore: firestore);
    await repository.startGame(code: code, totalRounds: 1, mode: RouletteMode.personOnly);

    await repository.spin(code);

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('phase'), 'revealed');
    expect(gameSnapshot.get('resultUid'), 'uid-host');
    expect(gameSnapshot.get('resultNickname'), '방장');
    expect(gameSnapshot.get('resultMissionText'), personOnlyPenaltyText);

    final historySnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .collection('history')
        .doc('1')
        .get();
    final results = historySnapshot.get('results') as List<dynamic>;
    expect(results, hasLength(1));
    expect(results.first['uid'], 'uid-host');
    expect(results.first['missionText'], personOnlyPenaltyText);
  });

  test('spin in personAndMission mode assigns a mission from the given pool', () async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = RouletteRepository(firestore: firestore);
    await repository.startGame(
      code: code,
      totalRounds: 1,
      mode: RouletteMode.personAndMission,
      missionPool: ['커스텀 미션 A'],
    );

    await repository.spin(code);

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('resultMissionText'), '커스텀 미션 A');
  });

  test('startNextRound advances the round and resets the result fields', () async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = RouletteRepository(firestore: firestore);
    await repository.startGame(code: code, totalRounds: 2, mode: RouletteMode.personOnly);
    await repository.spin(code);

    await repository.startNextRound(code);

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('roundIndex'), 2);
    expect(gameSnapshot.get('phase'), 'idle');
    expect(gameSnapshot.get('resultUid'), isNull);
  });

  test('watchRouletteRound emits the current round', () async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = RouletteRepository(firestore: firestore);
    await repository.startGame(code: code, totalRounds: 1, mode: RouletteMode.personOnly);

    final round = await repository.watchRouletteRound(code).first;

    expect(round, isNotNull);
    expect(round!.mode, RouletteMode.personOnly);
    expect(round.phase, RoulettePhase.idle);
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/roulette_repository_test.dart
```

Expected: FAIL (`lib/src/game/roulette_repository.dart`, `lib/src/game/roulette_round.dart` 파일이 없어서 컴파일 에러)

- [ ] **Step 3: RouletteRound 모델 작성**

`lib/src/game/roulette_round.dart` 전체를 다음으로 작성:

```dart
import 'default_missions.dart';

enum RouletteMode { personOnly, personAndMission }

enum RoulettePhase { idle, revealed }

class RouletteRound {
  const RouletteRound({
    required this.mode,
    required this.roundIndex,
    required this.totalRounds,
    required this.phase,
    required this.missionPool,
    required this.resultUid,
    required this.resultNickname,
    required this.resultMissionText,
  });

  final RouletteMode mode;
  final int roundIndex;
  final int totalRounds;
  final RoulettePhase phase;
  final List<String> missionPool;
  final String? resultUid;
  final String? resultNickname;
  final String? resultMissionText;

  factory RouletteRound.fromMap(Map<String, dynamic> map) {
    return RouletteRound(
      mode: RouletteMode.values.byName(map['mode'] as String),
      roundIndex: map['roundIndex'] as int,
      totalRounds: map['totalRounds'] as int,
      phase: RoulettePhase.values.byName(map['phase'] as String),
      missionPool: (map['missionPool'] as List<dynamic>?)?.cast<String>() ?? defaultMissions,
      resultUid: map['resultUid'] as String?,
      resultNickname: map['resultNickname'] as String?,
      resultMissionText: map['resultMissionText'] as String?,
    );
  }
}
```

- [ ] **Step 4: RouletteRepository 작성**

`lib/src/game/roulette_repository.dart` 전체를 다음으로 작성:

```dart
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'default_missions.dart';
import 'roulette_round.dart';

const personOnlyPenaltyText = '당첨! 한 잔 마시기';

class RouletteRepository {
  RouletteRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;
  final Random _random = Random();

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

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

  Future<void> startGame({
    required String code,
    required int totalRounds,
    required RouletteMode mode,
    List<String>? missionPool,
  }) async {
    final pool = missionPool ?? defaultMissions;
    await _clearCollection(_historyRef(code));

    final batch = _firestore.batch();
    batch.set(_gameRef(code), {
      'gameType': 'roulette',
      'mode': mode.name,
      'roundIndex': 1,
      'totalRounds': totalRounds,
      'phase': RoulettePhase.idle.name,
      'missionPool': pool,
      'resultUid': null,
      'resultNickname': null,
      'resultMissionText': null,
    });
    batch.update(_roomRef(code), {
      'status': RoomStatus.playing.name,
      'selectedGameType': 'roulette',
    });
    await batch.commit();
  }

  Future<void> spin(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    if (!gameSnapshot.exists) return;
    final gameData = gameSnapshot.data()!;
    if (gameData['phase'] != RoulettePhase.idle.name) return;

    final mode = RouletteMode.values.byName(gameData['mode'] as String);
    final missionPool =
        (gameData['missionPool'] as List<dynamic>?)?.cast<String>() ?? defaultMissions;

    final participantsSnapshot = await _roomRef(code).collection('participants').get();
    final participants = participantsSnapshot.docs;
    final winner = participants[_random.nextInt(participants.length)];
    final winnerUid = winner.id;
    final winnerNickname = winner.data()['nickname'] as String;
    final missionText = mode == RouletteMode.personOnly
        ? personOnlyPenaltyText
        : missionPool[_random.nextInt(missionPool.length)];

    final batch = _firestore.batch();
    batch.update(_gameRef(code), {
      'phase': RoulettePhase.revealed.name,
      'resultUid': winnerUid,
      'resultNickname': winnerNickname,
      'resultMissionText': missionText,
    });
    batch.set(_historyRef(code).doc('${gameData['roundIndex']}'), {
      'roundIndex': gameData['roundIndex'],
      'results': [
        {'uid': winnerUid, 'nickname': winnerNickname, 'missionText': missionText},
      ],
      'completedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> startNextRound(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    final gameData = gameSnapshot.data()!;
    final nextRoundIndex = (gameData['roundIndex'] as int) + 1;

    await _gameRef(code).update({
      'roundIndex': nextRoundIndex,
      'phase': RoulettePhase.idle.name,
      'resultUid': null,
      'resultNickname': null,
      'resultMissionText': null,
    });
  }

  Stream<RouletteRound?> watchRouletteRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return RouletteRound.fromMap(snapshot.data()!);
    });
  }
}
```

- [ ] **Step 5: roulette_providers.dart 작성**

`lib/src/game/roulette_providers.dart` 전체를 다음으로 작성:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'roulette_repository.dart';
import 'roulette_round.dart';

final rouletteRepositoryProvider = Provider<RouletteRepository>((ref) {
  return RouletteRepository(firestore: ref.watch(firestoreProvider));
});

final rouletteRoundProvider = StreamProvider.family<RouletteRound?, String>((ref, code) {
  return ref.watch(rouletteRepositoryProvider).watchRouletteRound(code);
});
```

- [ ] **Step 6: 테스트 통과 확인**

```bash
flutter test test/src/game/roulette_repository_test.dart
```

Expected: PASS (5개 테스트 모두 통과)

- [ ] **Step 7: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 8: 커밋**

```bash
git add lib/src/game/roulette_round.dart lib/src/game/roulette_repository.dart lib/src/game/roulette_providers.dart test/src/game/roulette_repository_test.dart
git commit -m "feat: add RouletteRound model and RouletteRepository"
```

---

### Task 3: RouletteSettingsScreen

**Files:**
- Create: `lib/src/game/roulette_settings_screen.dart`
- Test: `test/src/game/roulette_settings_screen_test.dart`

**Interfaces:**
- Consumes: `MissionChecklist`(Task 1), `RouletteMode`/`rouletteRepositoryProvider`(Task 2), `roomProvider`/`roomRepositoryProvider`(기존)
- Produces: `RouletteSettingsScreen({required String code})` — Task 5(`GameTypeScreen`)에서 사용

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/game/roulette_settings_screen_test.dart` 전체를 다음으로 작성:

```dart
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/default_missions.dart';
import 'package:drinking_game/src/game/roulette_settings_screen.dart';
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
        child: MaterialApp(home: RouletteSettingsScreen(code: code)),
      ),
    );
  }

  testWidgets('defaults to 사람 뽑기 mode with no mission checklist shown', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    expect(find.text('1'), findsOneWidget);
    expect(find.text('미션 선택'), findsNothing);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('gameType'), 'roulette');
    expect(gameSnapshot.get('mode'), 'personOnly');
    expect(gameSnapshot.get('totalRounds'), 1);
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

  testWidgets('selecting 사람+미션 뽑기 reveals the mission checklist, all checked by default',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.tap(find.text('사람+미션 뽑기'));
    await tester.pumpAndSettle();

    expect(find.text('미션 선택'), findsOneWidget);
    final tile = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, defaultMissions.first),
    );
    expect(tile.value, isTrue);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('mode'), 'personAndMission');
    final missionPool = (gameSnapshot.get('missionPool') as List<dynamic>).cast<String>();
    expect(missionPool.toSet(), defaultMissions.toSet());
  });

  testWidgets('사람+미션 뽑기 with no missions selected shows an error and does not start',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.tap(find.text('사람+미션 뽑기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('전체 취소'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.text('미션을 하나 이상 선택해주세요.'), findsOneWidget);
    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.exists, isFalse);
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/roulette_settings_screen_test.dart
```

Expected: FAIL (`lib/src/game/roulette_settings_screen.dart` 파일이 없어서 컴파일 에러)

- [ ] **Step 3: RouletteSettingsScreen 작성**

`lib/src/game/roulette_settings_screen.dart` 전체를 다음으로 작성:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_providers.dart';
import 'default_missions.dart';
import 'mission_checklist.dart';
import 'roulette_providers.dart';
import 'roulette_round.dart';

class RouletteSettingsScreen extends ConsumerStatefulWidget {
  const RouletteSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<RouletteSettingsScreen> createState() => _RouletteSettingsScreenState();
}

class _RouletteSettingsScreenState extends ConsumerState<RouletteSettingsScreen> {
  int _totalRounds = 1;
  RouletteMode _mode = RouletteMode.personOnly;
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

  void _ensureSelectionInitialized(List<String>? customMissions) {
    if (_selectionInitialized || customMissions == null) return;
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
    if (_mode == RouletteMode.personAndMission && _selectedMissions.isEmpty) {
      setState(() => _errorMessage = '미션을 하나 이상 선택해주세요.');
      return;
    }
    setState(() {
      _isStarting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(rouletteRepositoryProvider).startGame(
            code: widget.code,
            totalRounds: _totalRounds,
            mode: _mode,
            missionPool: _selectedMissions.toList(),
          );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      debugPrint('RouletteSettingsScreen startGame error: $e');
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomProvider(widget.code)).value;
    _ensureSelectionInitialized(room?.customMissions);
    final customMissions = room?.customMissions ?? const <String>[];
    final allMissions = [...customMissions, ...defaultMissions];

    return Scaffold(
      appBar: AppBar(title: const Text('룰렛 설정')),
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
            RadioListTile<RouletteMode>(
              title: const Text('사람 뽑기'),
              value: RouletteMode.personOnly,
              groupValue: _mode,
              onChanged: (value) => setState(() => _mode = value!),
            ),
            RadioListTile<RouletteMode>(
              title: const Text('사람+미션 뽑기'),
              value: RouletteMode.personAndMission,
              groupValue: _mode,
              onChanged: (value) => setState(() => _mode = value!),
            ),
            if (_mode == RouletteMode.personAndMission)
              Expanded(
                child: MissionChecklist(
                  allMissions: allMissions,
                  customMissions: customMissions,
                  selectedMissions: _selectedMissions,
                  onToggle: (mission, checked) => setState(() {
                    if (checked) {
                      _selectedMissions.add(mission);
                    } else {
                      _selectedMissions.remove(mission);
                    }
                  }),
                  onSelectAll: () => setState(() => _selectedMissions.addAll(allMissions)),
                  onDeselectAll: () => setState(() => _selectedMissions.clear()),
                  onRemoveCustomMission: _removeCustomMission,
                  customMissionController: _customMissionController,
                  onAddCustomMission: _addCustomMission,
                ),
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
flutter test test/src/game/roulette_settings_screen_test.dart
```

Expected: PASS (4개 테스트 모두 통과)

- [ ] **Step 5: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 6: 커밋**

```bash
git add lib/src/game/roulette_settings_screen.dart test/src/game/roulette_settings_screen_test.dart
git commit -m "feat: add RouletteSettingsScreen"
```

---

### Task 4: RouletteScreen

**Files:**
- Create: `lib/src/game/roulette_screen.dart`
- Test: `test/src/game/roulette_screen_test.dart`

**Interfaces:**
- Consumes: `RouletteRepository`/`RouletteRound`/`rouletteRepositoryProvider`/`rouletteRoundProvider`(Task 2), `roomProvider`/`roomRepositoryProvider`(기존)
- Produces: `RouletteScreen({required String code, required bool isHost})` — Task 6(`RoomLobbyScreen`)에서 사용

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/game/roulette_screen_test.dart` 전체를 다음으로 작성:

```dart
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/roulette_repository.dart';
import 'package:drinking_game/src/game/roulette_round.dart';
import 'package:drinking_game/src/game/roulette_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpRoulette(
    WidgetTester tester, {
    required FakeFirebaseFirestore firestore,
    required MockFirebaseAuth firebaseAuth,
    required String code,
    required bool isHost,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: RouletteScreen(code: code, isHost: isHost)),
      ),
    );
    // fake_cloud_firestore delivers a stream's first value via chained
    // microtasks -- a few zero-duration pumps let those resolve before we
    // assert on the built tree. Increase this if the RED run shows the
    // first assertion still seeing stale/loading state.
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }
  }

  testWidgets('idle phase shows 돌리기 only for the game selector', (tester) async {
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
    await RouletteRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      mode: RouletteMode.personOnly,
    );

    await pumpRoulette(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );

    expect(find.text('돌리기'), findsOneWidget);
  });

  testWidgets('idle phase shows waiting text for a non-selector', (tester) async {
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
    await RouletteRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      mode: RouletteMode.personOnly,
    );

    await pumpRoulette(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: false,
    );

    expect(find.text('돌리기'), findsNothing);
    expect(find.text('게임선택자가 돌리기를 누르면 시작됩니다.'), findsOneWidget);
  });

  testWidgets('tapping 돌리기 shows suspense text, then reveals the result', (tester) async {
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
    await RouletteRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      mode: RouletteMode.personOnly,
    );

    await pumpRoulette(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );

    await tester.tap(find.text('돌리기'));
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }

    expect(find.text('두구두구두구...'), findsOneWidget);
    expect(find.textContaining('당첨:'), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('당첨: 방장'), findsOneWidget);
  });

  testWidgets('revealed phase shows 다음 라운드 when more rounds remain', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final repository = RouletteRepository(firestore: firestore);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.startGame(code: code, totalRounds: 2, mode: RouletteMode.personOnly);
    await repository.spin(code);

    await pumpRoulette(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('다음 라운드'), findsOneWidget);

    await tester.tap(find.text('다음 라운드'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('roundIndex'), 2);
    expect(gameSnapshot.get('phase'), 'idle');
  });

  testWidgets('revealed phase shows 대기실로 돌아가기 on the last round', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final repository = RouletteRepository(firestore: firestore);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await repository.startGame(code: code, totalRounds: 1, mode: RouletteMode.personOnly);
    await repository.spin(code);

    await pumpRoulette(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('대기실로 돌아가기'), findsOneWidget);

    await tester.tap(find.text('대기실로 돌아가기'));
    await tester.pumpAndSettle();

    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('status'), 'waiting');
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/roulette_screen_test.dart
```

Expected: FAIL (`lib/src/game/roulette_screen.dart` 파일이 없어서 컴파일 에러)

- [ ] **Step 3: RouletteScreen 작성**

`lib/src/game/roulette_screen.dart` 전체를 다음으로 작성:

```dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'roulette_providers.dart';
import 'roulette_round.dart';

class RouletteScreen extends ConsumerStatefulWidget {
  const RouletteScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<RouletteScreen> createState() => _RouletteScreenState();
}

class _RouletteScreenState extends ConsumerState<RouletteScreen> {
  Timer? _suspenseTimer;
  int? _suspenseTicksRemaining;
  int? _suspenseForRoundIndex;

  @override
  void dispose() {
    _suspenseTimer?.cancel();
    super.dispose();
  }

  void _startSuspense(int roundIndex) {
    if (_suspenseForRoundIndex == roundIndex) return;
    _suspenseTimer?.cancel();
    _suspenseForRoundIndex = roundIndex;
    _suspenseTicksRemaining = 2;
    _suspenseTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        _suspenseTicksRemaining = (_suspenseTicksRemaining ?? 0) - 1;
      });
      if (_suspenseTicksRemaining! <= 0) {
        _suspenseTimer?.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(rouletteRoundProvider(widget.code));

    ref.listen(rouletteRoundProvider(widget.code), (previous, next) {
      final round = next.value;
      if (round != null && round.phase == RoulettePhase.revealed) {
        _startSuspense(round.roundIndex);
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('룰렛'),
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
          if (round.phase == RoulettePhase.idle) {
            return _IdleView(code: widget.code);
          }
          final showingSuspense = _suspenseForRoundIndex == round.roundIndex &&
              (_suspenseTicksRemaining ?? 0) > 0;
          if (showingSuspense) {
            return const Center(child: Text('두구두구두구...'));
          }
          return _RevealedView(code: widget.code, round: round);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) {
          debugPrint('RouletteScreen error: $error');
          return Center(child: Text('오류: $error'));
        },
      ),
    );
  }
}

class _IdleView extends ConsumerWidget {
  const _IdleView({required this.code});

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final isGameSelector = ref.watch(roomProvider(code)).value?.gameSelectorUid == myUid;

    return Center(
      child: isGameSelector
          ? ElevatedButton(
              onPressed: () => ref.read(rouletteRepositoryProvider).spin(code),
              child: const Text('돌리기'),
            )
          : const Text('게임선택자가 돌리기를 누르면 시작됩니다.'),
    );
  }
}

class _RevealedView extends ConsumerWidget {
  const _RevealedView({required this.code, required this.round});

  final String code;
  final RouletteRound round;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final isGameSelector = ref.watch(roomProvider(code)).value?.gameSelectorUid == myUid;
    final isLastRound = round.roundIndex >= round.totalRounds;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text('당첨: ${round.resultNickname}'),
              Text(round.resultMissionText ?? ''),
            ],
          ),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.all(16),
          child: isGameSelector
              ? ElevatedButton(
                  onPressed: () => isLastRound
                      ? ref
                          .read(roomRepositoryProvider)
                          .updateStatus(code: code, status: RoomStatus.waiting)
                      : ref.read(rouletteRepositoryProvider).startNextRound(code),
                  child: Text(isLastRound ? '대기실로 돌아가기' : '다음 라운드'),
                )
              : const Text('게임선택자가 다음 단계를 진행할 때까지 기다려주세요.'),
        ),
      ],
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/roulette_screen_test.dart
```

Expected: PASS (5개 테스트 모두 통과). "tapping 돌리기 shows suspense text..." 테스트에서 탭 직후 pump 3번으로 "두구두구두구..."가 아직 안 보이면(즉, 이미 결과가 떠버렸거나 반대로 로딩 상태로 남아있으면) pump 횟수를 조정한다 — 이 부분은 실제 RED 실행 결과를 보고 조정이 필요할 수 있다.

- [ ] **Step 5: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 6: 커밋**

```bash
git add lib/src/game/roulette_screen.dart test/src/game/roulette_screen_test.dart
git commit -m "feat: add RouletteScreen with tick-based suspense reveal"
```

---

### Task 5: 게임 카탈로그 갱신 + GameTypeScreen 분기

**Files:**
- Modify: `lib/src/game/game_catalog.dart`
- Modify: `lib/src/game/game_type_screen.dart`
- Modify: `test/src/game/game_category_screen_test.dart`
- Modify: `test/src/game/game_type_screen_test.dart`

**Interfaces:**
- Consumes: `RouletteSettingsScreen`(Task 3)
- Produces: 없음 (분류/종류 선택 화면이 룰렛을 인식하게 되는 통합 지점)

- [ ] **Step 1: 실패하는 테스트로 기존 테스트 수정 + 새 테스트 추가**

`test/src/game/game_category_screen_test.dart`에서 다음 줄을:

```dart
    expect(find.text('준비중'), findsNWidgets(3));
```

다음으로 교체(룰렛도 활성화되어 "준비중"이 3개에서 2개로 줄어듦):

```dart
    expect(find.text('준비중'), findsNWidgets(2));
```

`test/src/game/game_type_screen_test.dart` 상단 import에 추가:

```dart
import 'package:drinking_game/src/game/roulette_settings_screen.dart';
```

그리고 `main()` 안, 마지막 테스트가 끝나는 `}` 바로 다음(파일 끝, `main()`을 닫는 `}` 이전)에 추가:

```dart

  testWidgets('shows the game types in the roulette category', (tester) async {
    final category = gameCatalog.firstWhere((c) => c.id == 'roulette');
    await tester.pumpWidget(
      MaterialApp(home: GameTypeScreen(code: '123456', category: category)),
    );

    expect(find.text('룰렛'), findsOneWidget);
  });

  testWidgets('tapping 룰렛 opens the roulette settings screen', (tester) async {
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
    final category = gameCatalog.firstWhere((c) => c.id == 'roulette');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: GameTypeScreen(code: code, category: category)),
      ),
    );

    await tester.tap(find.text('룰렛'));
    await tester.pumpAndSettle();

    expect(find.byType(RouletteSettingsScreen), findsOneWidget);
  });
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_category_screen_test.dart test/src/game/game_type_screen_test.dart
```

Expected: FAIL (룰렛 카테고리가 아직 비어 있고, `GameTypeScreen`이 아직 `RouletteSettingsScreen`을 모름)

- [ ] **Step 3: game_catalog.dart 수정**

`lib/src/game/game_catalog.dart`에서 다음 줄을:

```dart
  GameCategory(id: 'roulette', label: '회전·룰렛배정', gameTypes: []),
```

다음으로 교체:

```dart
  GameCategory(
    id: 'roulette',
    label: '회전·룰렛배정',
    gameTypes: [
      GameTypeInfo(id: 'roulette', label: '룰렛', available: true),
    ],
  ),
```

- [ ] **Step 4: GameTypeScreen 수정**

`lib/src/game/game_type_screen.dart` 상단 import에 추가:

```dart
import 'roulette_settings_screen.dart';
```

다음 코드를:

```dart
              onTap: gameType.available
                  ? () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => RoundSettingsScreen(code: code)),
                      );
                    }
                  : null,
```

다음으로 교체:

```dart
              onTap: gameType.available
                  ? () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => gameType.id == 'roulette'
                              ? RouletteSettingsScreen(code: code)
                              : RoundSettingsScreen(code: code),
                        ),
                      );
                    }
                  : null,
```

- [ ] **Step 5: 테스트 통과 확인**

```bash
flutter test test/src/game/game_category_screen_test.dart test/src/game/game_type_screen_test.dart
```

Expected: PASS (각각 기존 테스트 + 새 테스트 전부 통과)

- [ ] **Step 6: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 7: 커밋**

```bash
git add lib/src/game/game_catalog.dart lib/src/game/game_type_screen.dart test/src/game/game_category_screen_test.dart test/src/game/game_type_screen_test.dart
git commit -m "feat: activate the roulette game type in the catalog and GameTypeScreen"
```

---

### Task 6: RoomLobbyScreen 분기 + GameRepository.startGame의 selectedGameType 기록

**Files:**
- Modify: `lib/src/game/game_repository.dart`
- Modify: `lib/src/room/room_lobby_screen.dart`
- Modify: `test/src/game/game_repository_test.dart`
- Modify: `test/src/room/room_lobby_screen_test.dart`

**Interfaces:**
- Consumes: `RouletteScreen`(Task 4), `RouletteRepository`/`RouletteMode`(Task 2)
- Produces: 없음 (이 계획의 최종 통합 지점 — 카드뽑기/룰렛 두 게임이 실제로 공존하는 방에서 올바른 화면이 뜨는 것을 보장)

- [ ] **Step 1: 실패하는 테스트로 기존 테스트 수정**

`test/src/game/game_repository_test.dart`에서 `test('creates a game/current document and sets the room to playing', ...)` 안의 `expect(roomSnapshot.get('status'), 'playing');` 바로 다음 줄에 추가:

```dart
      expect(roomSnapshot.get('selectedGameType'), 'cardDraw');
```

`test/src/room/room_lobby_screen_test.dart` 상단 import에 추가:

```dart
import 'package:drinking_game/src/game/roulette_repository.dart';
import 'package:drinking_game/src/game/roulette_round.dart';
import 'package:drinking_game/src/game/roulette_screen.dart';
```

그리고 `main()` 안, 마지막 테스트(`'playing status shows the real CardDrawScreen instead of a placeholder'`)가 끝나는 `}` 바로 다음(파일 끝, `main()`을 닫는 `}` 이전)에 추가:

```dart

  testWidgets('playing status with roulette selectedGameType shows RouletteScreen',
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
    await RouletteRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      mode: RouletteMode.personOnly,
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.byType(RouletteScreen), findsOneWidget);
  });
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_repository_test.dart test/src/room/room_lobby_screen_test.dart
```

Expected: FAIL (`selectedGameType`이 아직 `game/current` 문서 쓰기에 없고, `RoomLobbyScreen`이 여전히 무조건 `CardDrawScreen`을 보여줌)

- [ ] **Step 3: GameRepository.startGame 수정**

`lib/src/game/game_repository.dart`에서 다음 줄을:

```dart
    batch.update(_roomRef(code), {'status': RoomStatus.playing.name});
```

다음으로 교체:

```dart
    batch.update(_roomRef(code), {
      'status': RoomStatus.playing.name,
      'selectedGameType': 'cardDraw',
    });
```

- [ ] **Step 4: RoomLobbyScreen 수정**

`lib/src/room/room_lobby_screen.dart` 상단 import에 추가:

```dart
import '../game/roulette_screen.dart';
```

다음 코드를:

```dart
          if (room.status == RoomStatus.playing) {
            return CardDrawScreen(code: code, isHost: room.isHost(myUid));
          }
```

다음으로 교체:

```dart
          if (room.status == RoomStatus.playing) {
            if (room.selectedGameType == 'roulette') {
              return RouletteScreen(code: code, isHost: room.isHost(myUid));
            }
            return CardDrawScreen(code: code, isHost: room.isHost(myUid));
          }
```

- [ ] **Step 5: 테스트 통과 확인**

```bash
flutter test test/src/game/game_repository_test.dart test/src/room/room_lobby_screen_test.dart
```

Expected: PASS (기존 테스트 포함 전체 통과)

- [ ] **Step 6: 전체 테스트 스위트 실행 및 정적 분석**

```bash
flutter test
flutter analyze
```

Expected: 모든 테스트 PASS, 새로운 경고 없음

- [ ] **Step 7: 커밋**

```bash
git add lib/src/game/game_repository.dart lib/src/room/room_lobby_screen.dart test/src/game/game_repository_test.dart test/src/room/room_lobby_screen_test.dart
git commit -m "feat: dispatch RoomLobbyScreen between CardDrawScreen and RouletteScreen by selectedGameType"
```

---

### Task 7: 수동 검증 (실제 브라우저, 2개 이상 계정)

> ⚠️ 이 작업은 사람이 직접 수행해야 합니다.

**Files:** 없음 (검증 전용)

- [ ] **Step 1: 전체 테스트 & 정적 분석**

```bash
flutter test
flutter analyze
```

- [ ] **Step 2: 룰렛 게임 흐름 확인**

방을 만들고 "게임 시작" → 분류 선택에서 "회전·룰렛배정"이 이제 탭 가능한지("말하기·맞추기"/"반응·순발력"만 "준비중") 확인 → 탭 → 종류 선택에서 "룰렛" 탭 → 룰렛 설정 화면에서 라운드 수/모드 선택 확인.

- [ ] **Step 3: 사람 뽑기 모드 확인**

"사람 뽑기" 모드로 시작 → 게임선택자에게만 "돌리기" 버튼이 보이는지, 다른 참가자는 대기 문구만 보이는지 확인. "돌리기" 클릭 → 잠시 "두구두구두구..." 후 결과("당첨: OOO" + "당첨! 한 잔 마시기")가 모든 화면에 동시에 뜨는지 확인.

- [ ] **Step 4: 사람+미션 뽑기 모드 확인**

"사람+미션 뽑기" 모드로 설정 화면에서 미션 체크리스트(전체선택/전체취소, 커스텀 미션 추가 포함)가 카드뽑기와 동일하게 동작하는지 확인 후 시작 → 결과에 미션 문구가 함께 나오는지 확인.

- [ ] **Step 5: 라운드 반복 및 이전 결과 보기 확인**

라운드 수를 2 이상으로 설정 → "다음 라운드" 버튼으로 반복되는지, 마지막 라운드에서 "대기실로 돌아가기"로 바뀌는지 확인. 대기실에서 "이전 결과 보기"를 눌러 룰렛 라운드 결과도 "닉네임 - 미션(또는 벌칙 문구)" 형태로 표시되는지 확인.

---

## 다음 계획 (범위 밖)

- 말하기/맞추기, 반응/순발력 카테고리의 실제 게임 구현
- 룰렛 회전 애니메이션, 카드 실제 그래픽 등 화면 디자인 다듬기
