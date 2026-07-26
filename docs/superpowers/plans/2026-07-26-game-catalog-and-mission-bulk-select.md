# 게임 분류/종류 선택 & 미션 전체선택·전체취소 구현 계획 (Plan 5)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `RoundSettingsScreen`의 미션 체크리스트에 전체선택/전체취소 버튼을 추가하고, "게임 시작"을 누르면 곧바로 카드뽑기 설정 화면으로 가는 대신 게임 분류(카드게임/말하기·맞추기/반응·순발력/회전·룰렛배정) → 게임 종류(현재는 카드뽑기 1개) 선택을 거치도록 한다.

**Architecture:** 정적 데이터 파일 `game_catalog.dart`에 분류/종류 목록을 하드코딩하고, 이를 보여주는 얇은 두 개의 `StatelessWidget` 화면(`GameCategoryScreen`, `GameTypeScreen`)을 새로 만든다. `RoomLobbyScreen`의 "게임 시작" 버튼이 `RoundSettingsScreen`으로 직접 가는 대신 `GameCategoryScreen`으로 가도록 한 줄만 바꾼다. 미션 전체선택/전체취소는 `RoundSettingsScreen`에 버튼 두 개만 추가하는 국소적인 변경이다.

**Tech Stack:** Flutter, flutter_riverpod (기존과 동일, 신규 패키지 없음). 새 화면들은 Firebase/Riverpod 상태가 필요 없는 순수 정적 UI라 `ConsumerWidget`이 아닌 일반 `StatelessWidget`으로 만든다.

## Global Constraints

- 게임 분류는 정확히 4개: `카드게임`(id: `cardGame`), `말하기·맞추기`(id: `talkGuess`), `반응·순발력`(id: `reaction`), `회전·룰렛배정`(id: `roulette`). 지금 실제로 동작하는 게임은 `카드게임` 안의 `카드 뽑기`(id: `cardDraw`) 하나뿐이고, 나머지 3개 분류는 게임 종류가 비어 있어(`gameTypes: []`) 전부 "준비중" 취급된다.
- 분류 안에 활성화된(`available: true`) 게임 종류가 하나도 없으면 그 분류 자체가 "준비중"으로 비활성화된다(탭 안 됨, 회색 텍스트 + "준비중" `Chip`). 종류 단위로도 `available` 플래그를 지원하되, 지금은 `cardDraw` 외에 실제로 쓰이는 예는 없다.
- 게임 종류가 하나뿐인 분류(`카드게임`)를 선택해도 항상 "게임 종류 선택" 화면을 한 번 보여준다 — 항목 개수와 무관하게 분류→종류→설정 3단계를 항상 유지한다.
- `Room.selectedGameType` 필드는 이번 범위에서 건드리지 않는다. 게임 분류/종류 선택은 순수 클라이언트 내비게이션이며 Firestore에 새로 저장하는 값은 없다.
- 미션 전체선택/전체취소는 기존 `_selectedMissions`(Set)를 직접 조작할 뿐, `_start()`의 기존 "미션을 하나 이상 선택해주세요" 검증 로직은 그대로 둔다.

## File Structure

**Create:**
- `lib/src/game/game_catalog.dart` — `GameTypeInfo`, `GameCategory`, `gameCatalog` 정적 데이터
- `lib/src/game/game_category_screen.dart` — 분류 선택 화면
- `lib/src/game/game_type_screen.dart` — 종류 선택 화면
- 각각의 테스트 파일

**Modify:**
- `lib/src/game/round_settings_screen.dart` — 전체선택/전체취소 버튼 추가
- `lib/src/room/room_lobby_screen.dart` — "게임 시작"이 `GameCategoryScreen`으로 이동하도록 변경
- `test/src/game/round_settings_screen_test.dart`, `test/src/room/room_lobby_screen_test.dart`

---

### Task 1: RoundSettingsScreen — 미션 전체선택/전체취소

**Files:**
- Modify: `lib/src/game/round_settings_screen.dart`
- Modify: `test/src/game/round_settings_screen_test.dart`

**Interfaces:**
- Consumes: 없음 (기존 `_selectedMissions`, `allMissions` 로컬 상태만 사용)
- Produces: 없음 (이 화면 자체의 UI 개선, 다른 태스크가 의존하지 않음)

- [ ] **Step 1: 실패하는 테스트 추가**

`test/src/game/round_settings_screen_test.dart`의 `main()` 안, 마지막 테스트(`'shows an error when no missions are selected'`)가 끝나는 `}` 바로 다음(파일 끝, `main()`을 닫는 `}` 이전)에 추가:

```dart

  testWidgets('전체 선택 checks every mission', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(CheckboxListTile, defaultMissions.first));
    await tester.pumpAndSettle();
    await tester.tap(find.text('전체 선택'));
    await tester.pumpAndSettle();

    for (final mission in defaultMissions) {
      final tile = tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, mission),
      );
      expect(tile.value, isTrue);
    }
  });

  testWidgets('전체 취소 unchecks every mission and blocks starting', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.tap(find.text('전체 취소'));
    await tester.pumpAndSettle();

    for (final mission in defaultMissions) {
      final tile = tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, mission),
      );
      expect(tile.value, isFalse);
    }

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.text('미션을 하나 이상 선택해주세요.'), findsOneWidget);
  });
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/round_settings_screen_test.dart
```

Expected: FAIL ("전체 선택"/"전체 취소" 텍스트를 찾을 수 없어서 실패)

- [ ] **Step 3: RoundSettingsScreen 구현 수정**

`lib/src/game/round_settings_screen.dart`에서 다음 줄을 찾아:

```dart
            const Align(alignment: Alignment.centerLeft, child: Text('미션 선택')),
```

다음으로 교체:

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
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/round_settings_screen_test.dart
```

Expected: PASS (기존 8개 + 새 2개, 총 10개 테스트 통과)

- [ ] **Step 5: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 6: 커밋**

```bash
git add lib/src/game/round_settings_screen.dart test/src/game/round_settings_screen_test.dart
git commit -m "feat: add select-all/deselect-all buttons to the mission checklist"
```

---

### Task 2: 게임 카탈로그 정적 데이터

**Files:**
- Create: `lib/src/game/game_catalog.dart`
- Test: `test/src/game/game_catalog_test.dart`

**Interfaces:**
- Consumes: 없음
- Produces: `GameTypeInfo { id, label, available }`, `GameCategory { id, label, gameTypes, hasAvailableGame }`, `const gameCatalog: List<GameCategory>` — Task 3에서 사용

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/game/game_catalog_test.dart` 전체를 다음으로 작성:

```dart
import 'package:drinking_game/src/game/game_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gameCatalog has exactly 4 categories', () {
    expect(gameCatalog.length, 4);
    expect(gameCatalog.map((c) => c.id), [
      'cardGame',
      'talkGuess',
      'reaction',
      'roulette',
    ]);
  });

  test('cardGame is the only category with an available game', () {
    final cardGame = gameCatalog.firstWhere((c) => c.id == 'cardGame');
    expect(cardGame.label, '카드게임');
    expect(cardGame.hasAvailableGame, isTrue);
    expect(cardGame.gameTypes.single.id, 'cardDraw');
    expect(cardGame.gameTypes.single.label, '카드 뽑기');
    expect(cardGame.gameTypes.single.available, isTrue);

    for (final category in gameCatalog.where((c) => c.id != 'cardGame')) {
      expect(category.hasAvailableGame, isFalse, reason: '${category.id} should have no available games');
    }
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_catalog_test.dart
```

Expected: FAIL (`lib/src/game/game_catalog.dart` 파일이 없어서 컴파일 에러)

- [ ] **Step 3: game_catalog.dart 작성**

`lib/src/game/game_catalog.dart` 전체를 다음으로 작성:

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

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/game_catalog_test.dart
```

Expected: PASS

- [ ] **Step 5: 커밋**

```bash
git add lib/src/game/game_catalog.dart test/src/game/game_catalog_test.dart
git commit -m "feat: add static game category/type catalog"
```

---

### Task 3: GameCategoryScreen + GameTypeScreen — 분류/종류 선택 화면

`GameCategoryScreen`은 `GameTypeScreen`을 import해서 화면 전환에 쓰고, `GameTypeScreen`의 테스트는 `GameCategoryScreen`이 만드는 것과 동일한 `GameCategory` 데이터를 사용한다 — 두 화면이 서로 맞물려 있어 하나만 따로 리뷰/승인하기 어려우므로 한 태스크로 묶는다.

**Files:**
- Create: `lib/src/game/game_category_screen.dart`
- Create: `lib/src/game/game_type_screen.dart`
- Test: `test/src/game/game_category_screen_test.dart`
- Test: `test/src/game/game_type_screen_test.dart`

**Interfaces:**
- Consumes: `gameCatalog`/`GameCategory`/`GameTypeInfo`(Task 2), `RoundSettingsScreen`(기존, Plan 4)
- Produces: `GameCategoryScreen({required String code})`, `GameTypeScreen({required String code, required GameCategory category})` — `RoomLobbyScreen`(Task 4)에서 `GameCategoryScreen`을 사용

- [ ] **Step 1: 실패하는 테스트 작성 (GameTypeScreen)**

`test/src/game/game_type_screen_test.dart` 전체를 다음으로 작성:

```dart
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/game_catalog.dart';
import 'package:drinking_game/src/game/game_type_screen.dart';
import 'package:drinking_game/src/game/round_settings_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the game types in the given category', (tester) async {
    final category = gameCatalog.firstWhere((c) => c.id == 'cardGame');
    await tester.pumpWidget(
      MaterialApp(home: GameTypeScreen(code: '123456', category: category)),
    );

    expect(find.text('카드 뽑기'), findsOneWidget);
  });

  testWidgets('tapping 카드 뽑기 opens the round settings screen', (tester) async {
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
    final category = gameCatalog.firstWhere((c) => c.id == 'cardGame');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: GameTypeScreen(code: code, category: category)),
      ),
    );

    await tester.tap(find.text('카드 뽑기'));
    await tester.pumpAndSettle();

    expect(find.byType(RoundSettingsScreen), findsOneWidget);
    expect(find.text('라운드 수'), findsOneWidget);
  });
}
```

- [ ] **Step 2: 실패하는 테스트 작성 (GameCategoryScreen)**

`test/src/game/game_category_screen_test.dart` 전체를 다음으로 작성:

```dart
import 'package:drinking_game/src/game/game_category_screen.dart';
import 'package:drinking_game/src/game/game_type_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows all 4 categories, with 3 marked 준비중', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: GameCategoryScreen(code: '123456')),
    );

    expect(find.text('카드게임'), findsOneWidget);
    expect(find.text('말하기·맞추기'), findsOneWidget);
    expect(find.text('반응·순발력'), findsOneWidget);
    expect(find.text('회전·룰렛배정'), findsOneWidget);
    expect(find.text('준비중'), findsNWidgets(3));
  });

  testWidgets('tapping an unavailable category does nothing', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: GameCategoryScreen(code: '123456')),
    );

    await tester.tap(find.text('말하기·맞추기'));
    await tester.pumpAndSettle();

    expect(find.byType(GameTypeScreen), findsNothing);
  });

  testWidgets('tapping 카드게임 opens the game type screen', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: GameCategoryScreen(code: '123456')),
    );

    await tester.tap(find.text('카드게임'));
    await tester.pumpAndSettle();

    expect(find.byType(GameTypeScreen), findsOneWidget);
  });
}
```

- [ ] **Step 3: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_type_screen_test.dart test/src/game/game_category_screen_test.dart
```

Expected: FAIL (`lib/src/game/game_type_screen.dart`, `lib/src/game/game_category_screen.dart` 파일이 없어서 컴파일 에러)

- [ ] **Step 4: GameTypeScreen 작성**

`lib/src/game/game_type_screen.dart` 전체를 다음으로 작성:

```dart
import 'package:flutter/material.dart';

import '../game/round_settings_screen.dart';
import 'game_catalog.dart';

class GameTypeScreen extends StatelessWidget {
  const GameTypeScreen({required this.code, required this.category, super.key});

  final String code;
  final GameCategory category;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(category.label)),
      body: ListView(
        children: [
          for (final gameType in category.gameTypes)
            ListTile(
              title: Text(
                gameType.label,
                style: gameType.available ? null : TextStyle(color: Colors.grey.shade400),
              ),
              trailing: gameType.available ? null : const Chip(label: Text('준비중')),
              onTap: gameType.available
                  ? () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => RoundSettingsScreen(code: code)),
                      );
                    }
                  : null,
            ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 5: GameCategoryScreen 작성**

`lib/src/game/game_category_screen.dart` 전체를 다음으로 작성:

```dart
import 'package:flutter/material.dart';

import 'game_catalog.dart';
import 'game_type_screen.dart';

class GameCategoryScreen extends StatelessWidget {
  const GameCategoryScreen({required this.code, super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('게임 분류 선택')),
      body: ListView(
        children: [
          for (final category in gameCatalog)
            ListTile(
              title: Text(
                category.label,
                style: category.hasAvailableGame ? null : TextStyle(color: Colors.grey.shade400),
              ),
              trailing: category.hasAvailableGame ? null : const Chip(label: Text('준비중')),
              onTap: category.hasAvailableGame
                  ? () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => GameTypeScreen(code: code, category: category),
                        ),
                      );
                    }
                  : null,
            ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 6: 테스트 통과 확인**

```bash
flutter test test/src/game/game_type_screen_test.dart test/src/game/game_category_screen_test.dart
```

Expected: PASS (각각 2개, 3개, 총 5개 테스트 통과)

- [ ] **Step 7: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS

- [ ] **Step 8: 커밋**

```bash
git add lib/src/game/game_category_screen.dart lib/src/game/game_type_screen.dart test/src/game/game_category_screen_test.dart test/src/game/game_type_screen_test.dart
git commit -m "feat: add GameCategoryScreen and GameTypeScreen for choosing a game before settings"
```

---

### Task 4: RoomLobbyScreen — "게임 시작"이 분류 선택으로 이동

**Files:**
- Modify: `lib/src/room/room_lobby_screen.dart`
- Modify: `test/src/room/room_lobby_screen_test.dart`

**Interfaces:**
- Consumes: `GameCategoryScreen`(Task 3)
- Produces: 없음 (최종 통합 지점)

- [ ] **Step 1: 실패하는 테스트로 기존 테스트 교체**

`test/src/room/room_lobby_screen_test.dart` 상단의 다음 import 줄을:

```dart
import 'package:drinking_game/src/game/round_settings_screen.dart';
```

다음으로 교체:

```dart
import 'package:drinking_game/src/game/game_category_screen.dart';
```

그리고 다음 테스트 블록을:

```dart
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
```

다음으로 교체:

```dart
  testWidgets('tapping 게임 시작 opens the game category screen', (tester) async {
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

    expect(find.byType(GameCategoryScreen), findsOneWidget);
  });
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/room_lobby_screen_test.dart
```

Expected: FAIL (`RoomLobbyScreen`이 여전히 `RoundSettingsScreen`으로 이동해서 `GameCategoryScreen`을 찾지 못함)

- [ ] **Step 3: RoomLobbyScreen 구현 수정**

`lib/src/room/room_lobby_screen.dart` 상단의 다음 import 줄을:

```dart
import '../game/round_settings_screen.dart';
```

다음으로 교체:

```dart
import '../game/game_category_screen.dart';
```

그리고 다음 코드를:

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

다음으로 교체:

```dart
              if (room.gameSelectorUid == myUid)
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => GameCategoryScreen(code: code)),
                    );
                  },
                  child: const Text('게임 시작'),
                ),
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/room/room_lobby_screen_test.dart
```

Expected: PASS (기존 테스트 포함 전체 통과)

- [ ] **Step 5: 전체 테스트 스위트 실행 및 정적 분석**

```bash
flutter test
flutter analyze
```

Expected: 모든 테스트 PASS, 새로운 경고 없음 (특히 이제 쓰이지 않는 import가 없는지 확인)

- [ ] **Step 6: 커밋**

```bash
git add lib/src/room/room_lobby_screen.dart test/src/room/room_lobby_screen_test.dart
git commit -m "feat: navigate to GameCategoryScreen instead of RoundSettingsScreen from 게임 시작"
```

---

### Task 5: 수동 검증 (실제 브라우저)

> ⚠️ 이 작업은 사람이 직접 수행해야 합니다.

**Files:** 없음 (검증 전용)

- [ ] **Step 1: 전체 테스트 & 정적 분석**

```bash
flutter test
flutter analyze
```

- [ ] **Step 2: 미션 전체선택/전체취소 확인**

게임 설정 화면에서 몇 개 체크 해제 후 "전체 선택" → 전부 체크되는지 확인. "전체 취소" → 전부 해제되고 "시작" 눌렀을 때 에러가 뜨는지 확인.

- [ ] **Step 3: 게임 분류/종류 선택 흐름 확인**

방을 만들고 "게임 시작" 클릭 → 분류 선택 화면에서 "카드게임"만 탭 가능하고 나머지 3개는 회색 + "준비중" 배지로 탭이 안 되는지 확인. "카드게임" 탭 → 종류 선택 화면에서 "카드 뽑기"가 보이는지 확인. 탭 → 기존 게임 설정 화면으로 넘어가는지 확인. 뒤로가기로 종류 선택 → 분류 선택 → 대기실 순서로 잘 돌아가는지 확인.

---

## 다음 계획 (범위 밖)

- 말하기/맞추기, 반응/순발력, 회전/룰렛배정 카테고리의 실제 게임 구현
- 카드 실제 그래픽/애니메이션, 화면 디자인 다듬기
