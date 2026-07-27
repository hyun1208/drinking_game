# 게임 요소 비주얼 개편 구현 계획 (Plan 10)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 카드뽑기 화면의 미선택 카드(현재 인디고 배경 + 물음표 아이콘 단색)와 룰렛 화면(현재 순수 텍스트만)에 이모지/캐릭터를 적용해, 이전 디자인 브레인스토밍 세션(`docs/superpowers/specs/2026-07-27-visual-redesign-and-branding-design.md` 5절)에서 확정된 "카드마다 다른 이모지/캐릭터" 원칙을 반영한다.

**Architecture:** 기존 `GameCard.designId`(`design1`~`design4`, 현재 미사용)를 이모지에 매핑하는 순수 함수를 카드뽑기 화면에 추가하고, 미선택 카드의 아이콘을 이 이모지로 교체한다. 룰렛 화면에는 서스펜스/결과 공개 상태에 어울리는 이모지를 텍스트 옆에 추가한다. 새 위젯/모델/애니메이션은 추가하지 않는다 — 순수 시각 요소(이모지) 교체와 추가만 다룬다.

**Tech Stack:** Flutter (기존과 동일, 신규 패키지 없음).

## Global Constraints

- 카드 디자인→이모지 매핑: `design1`→🍺, `design2`→🎲, `design3`→🃏, `design4`→🥂. 알 수 없는 `designId`는 🎴로 폴백한다.
- **선택된(잠긴) 카드의 기존 표현(회색 배경 + `Icons.lock` 흰색 아이콘)은 그대로 유지한다** — 이번 변경은 "미선택" 카드에만 적용된다. 배경색(`Colors.indigo`/`Colors.grey`)도 이번 범위에서는 바꾸지 않는다 — 오직 미선택 카드의 아이콘을 이모지로 교체하는 것만 다룬다. 테마 시스템과의 색상 정합성은 이번 계획의 범위 밖이다.
- 룰렛의 기존 정확한 문구("두구두구두구...", "당첨: {닉네임}")는 **글자 그대로 유지**한다 — 이모지는 추가만 하고 기존 텍스트를 바꾸거나 이모지와 합치지 않는다(기존 정확 문자열 검증 테스트가 깨지지 않도록).
- 애니메이션(카드 뒤집기, 룰렛 회전 등)은 이번 범위 밖이다 — 다음 계획(애니메이션)에서 다룬다.

## File Structure

**Modify:**
- `lib/src/game/card_draw_screen.dart` — 미선택 카드 아이콘을 디자인별 이모지로 교체, 결과 목록에 참가자별 이모지 추가
- `test/src/game/card_draw_screen_test.dart` — 아이콘 기반 파인더를 이모지 기반 파인더로 교체, 디자인별 이모지 검증 테스트 추가
- `lib/src/game/roulette_screen.dart` — 대기(돌리기 버튼)/서스펜스/결과 공개 상태에 이모지 추가
- `test/src/game/roulette_screen_test.dart` — 새 이모지 표시 검증 테스트 추가

---

### Task 1: 카드뽑기 화면 이모지 적용

**Files:**
- Modify: `lib/src/game/card_draw_screen.dart`
- Modify: `test/src/game/card_draw_screen_test.dart`

**Interfaces:**
- Consumes: `GameCard.designId` (기존 필드, `lib/src/game/card.dart`)
- Produces: 없음

- [ ] **Step 1: 실패하는 테스트 추가**

`test/src/game/card_draw_screen_test.dart`의 `main()` 안, `pumpCardDraw` 헬퍼 정의 바로 다음(그리고 `expireRoundNow` 앞)에 새 헬퍼 함수를 추가:

```dart

  Finder findUnpickedCardEmoji() => find.byWidgetPredicate(
        (widget) => widget is Text && const {'🍺', '🎲', '🃏', '🥂'}.contains(widget.data),
      );
```

그 다음, 기존 테스트 4곳을 아래처럼 교체한다.

`'picking phase shows one card per participant'` 테스트의 마지막 줄:

```dart
    expect(find.byIcon(Icons.help_outline), findsNWidgets(2));
```

를 다음으로 교체:

```dart
    expect(findUnpickedCardEmoji(), findsNWidgets(2));
```

`'tapping an unpicked card marks it picked'` 테스트의:

```dart
    await tester.tap(find.byIcon(Icons.help_outline).first);
```

를 다음으로 교체:

```dart
    await tester.tap(findUnpickedCardEmoji());
```

`'tapping a second card after already picking one shows a snackbar'` 테스트의:

```dart
    await tester.tap(find.byIcon(Icons.help_outline));
```

를 다음으로 교체:

```dart
    await tester.tap(findUnpickedCardEmoji());
```

`'revealed phase shows results and lets the game selector return to the lobby'` 테스트에서, 다음 줄:

```dart
    expect(find.text('방장'), findsOneWidget);
    expect(find.text('대기실로 돌아가기'), findsOneWidget);
```

를 다음으로 교체(참가자별 결과 목록에 이모지가 붙는지 확인하는 줄 추가):

```dart
    expect(find.text('방장'), findsOneWidget);
    expect(find.text('🍺'), findsOneWidget);
    expect(find.text('대기실로 돌아가기'), findsOneWidget);
```

마지막으로, `main()`을 닫는 `}` 바로 앞(파일 끝)에 새 테스트를 추가:

```dart

  testWidgets('unpicked cards show a distinct emoji per card design', (tester) async {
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

    expect(find.text('🍺'), findsOneWidget);
    expect(find.text('🎲'), findsOneWidget);
  });
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/card_draw_screen_test.dart
```

Expected: FAIL (아직 이모지가 렌더링되지 않아 `findUnpickedCardEmoji()`/`find.text('🍺')`/`find.text('🎲')` 관련 검증이 실패)

- [ ] **Step 3: card_draw_screen.dart에 이모지 매핑 헬퍼 추가**

`lib/src/game/card_draw_screen.dart`에서, `import` 구문들 바로 다음, `class CardDrawScreen` 선언 이전에 다음 코드를 추가:

```dart

const _cardEmojiByDesignId = <String, String>{
  'design1': '🍺',
  'design2': '🎲',
  'design3': '🃏',
  'design4': '🥂',
};

String _cardEmoji(String designId) => _cardEmojiByDesignId[designId] ?? '🎴';

const _revealEmojis = ['🍺', '🎲', '🃏', '🥂', '🎉'];
```

- [ ] **Step 4: 미선택 카드에 이모지 적용**

`lib/src/game/card_draw_screen.dart`에서 다음 코드를:

```dart
                    child: Card(
                      color: card.pickedByUid == null ? Colors.indigo : Colors.grey,
                      child: Center(
                        child: Icon(
                          card.pickedByUid == null ? Icons.help_outline : Icons.lock,
                          color: Colors.white,
                        ),
                      ),
                    ),
```

다음으로 교체:

```dart
                    child: Card(
                      color: card.pickedByUid == null ? Colors.indigo : Colors.grey,
                      child: Center(
                        child: card.pickedByUid == null
                            ? Text(_cardEmoji(card.designId), style: const TextStyle(fontSize: 40))
                            : const Icon(Icons.lock, color: Colors.white),
                      ),
                    ),
```

- [ ] **Step 5: 결과 목록에 참가자별 이모지 추가**

`lib/src/game/card_draw_screen.dart`에서 다음 코드를:

```dart
            Expanded(
              child: ListView(
                children: [
                  for (final entry in entries)
                    ListTile(title: Text(entry.nickname), subtitle: Text(entry.missionText)),
                ],
              ),
            ),
```

다음으로 교체:

```dart
            Expanded(
              child: ListView(
                children: [
                  for (var i = 0; i < entries.length; i++)
                    ListTile(
                      leading: Text(
                        _revealEmojis[i % _revealEmojis.length],
                        style: const TextStyle(fontSize: 28),
                      ),
                      title: Text(entries[i].nickname),
                      subtitle: Text(entries[i].missionText),
                    ),
                ],
              ),
            ),
```

- [ ] **Step 6: 테스트 통과 확인**

```bash
flutter test test/src/game/card_draw_screen_test.dart
```

Expected: PASS (전체 통과)

- [ ] **Step 7: 커밋**

```bash
git add lib/src/game/card_draw_screen.dart test/src/game/card_draw_screen_test.dart
git commit -m "feat: show a distinct emoji per card design in card-draw"
```

---

### Task 2: 룰렛 화면 이모지 적용

**Files:**
- Modify: `lib/src/game/roulette_screen.dart`
- Modify: `test/src/game/roulette_screen_test.dart`

**Interfaces:**
- Consumes: 없음
- Produces: 없음

- [ ] **Step 1: 실패하는 테스트 추가**

`test/src/game/roulette_screen_test.dart`에서 `'idle phase shows 돌리기 only for the game selector'` 테스트의 마지막 줄:

```dart
    expect(find.text('돌리기'), findsOneWidget);
```

를 다음으로 교체:

```dart
    expect(find.text('돌리기'), findsOneWidget);
    expect(find.text('🎯'), findsOneWidget);
```

`'tapping 돌리기 shows suspense text, then reveals the result'` 테스트에서 다음 코드를:

```dart
    expect(find.text('두구두구두구...'), findsOneWidget);
    expect(find.textContaining('당첨:'), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('당첨: 방장'), findsOneWidget);
```

다음으로 교체:

```dart
    expect(find.text('두구두구두구...'), findsOneWidget);
    expect(find.text('🎲'), findsOneWidget);
    expect(find.textContaining('당첨:'), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('당첨: 방장'), findsOneWidget);
    expect(find.text('🎉'), findsOneWidget);
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/roulette_screen_test.dart
```

Expected: FAIL (아직 이모지가 렌더링되지 않아 `find.text('🎯')`/`find.text('🎲')`/`find.text('🎉')` 검증이 실패)

- [ ] **Step 3: 대기 상태(돌리기 버튼)에 이모지 추가**

`lib/src/game/roulette_screen.dart`에서 다음 코드를:

```dart
    return Center(
      child: isGameSelector
          ? ElevatedButton(
              onPressed: () => ref.read(rouletteRepositoryProvider).spin(code),
              child: const Text('돌리기'),
            )
          : const Text('게임선택자가 돌리기를 누르면 시작됩니다.'),
    );
```

다음으로 교체:

```dart
    return Center(
      child: isGameSelector
          ? ElevatedButton.icon(
              onPressed: () => ref.read(rouletteRepositoryProvider).spin(code),
              icon: const Text('🎯', style: TextStyle(fontSize: 20)),
              label: const Text('돌리기'),
            )
          : const Text('게임선택자가 돌리기를 누르면 시작됩니다.'),
    );
```

- [ ] **Step 4: 서스펜스 상태에 이모지 추가**

`lib/src/game/roulette_screen.dart`에서 다음 코드를:

```dart
          if (showingSuspense) {
            return const Center(child: Text('두구두구두구...'));
          }
```

다음으로 교체:

```dart
          if (showingSuspense) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('🎲', style: TextStyle(fontSize: 48)),
                  SizedBox(height: 8),
                  Text('두구두구두구...'),
                ],
              ),
            );
          }
```

- [ ] **Step 5: 결과 공개 상태에 이모지 추가**

`lib/src/game/roulette_screen.dart`에서 다음 코드를:

```dart
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text('당첨: ${round.resultNickname}'),
              Text(round.resultMissionText ?? ''),
            ],
          ),
        ),
```

다음으로 교체:

```dart
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Text('🎉', style: TextStyle(fontSize: 40)),
              Text('당첨: ${round.resultNickname}'),
              Text(round.resultMissionText ?? ''),
            ],
          ),
        ),
```

- [ ] **Step 6: 테스트 통과 확인**

```bash
flutter test test/src/game/roulette_screen_test.dart
```

Expected: PASS (전체 통과)

- [ ] **Step 7: 전체 테스트 스위트 실행 및 정적 분석**

```bash
flutter test
flutter analyze
```

Expected: 모든 테스트 PASS, 새로운 경고 없음

- [ ] **Step 8: 커밋**

```bash
git add lib/src/game/roulette_screen.dart test/src/game/roulette_screen_test.dart
git commit -m "feat: add emoji to roulette idle/suspense/reveal states"
```

---

### Task 3: 수동 검증 (실제 브라우저)

> ⚠️ 이 작업은 사람이 직접 수행해야 합니다.

**Files:** 없음 (검증 전용)

- [ ] **Step 1: 전체 테스트 & 정적 분석**

```bash
flutter test
flutter analyze
```

- [ ] **Step 2: 웹으로 실행**

```bash
flutter run -d chrome
```

- [ ] **Step 3: 확인**

카드뽑기 게임을 시작해 미선택 카드마다 서로 다른 이모지(🍺🎲🃏🥂)가 보이는지 확인. 카드를 선택하면 기존처럼 회색 배경 + 자물쇠 아이콘으로 바뀌는지 확인. 결과 공개 화면에서 참가자별 이모지가 함께 보이는지 확인. 룰렛 게임에서 "돌리기" 버튼에 🎯가, 서스펜스 화면에 🎲가, 결과 공개 화면에 🎉가 보이는지 확인.

---

## 다음 계획 (범위 밖)

- 카드 공개 뒤집기(flip) 애니메이션, 룰렛 서스펜스/결과 전환 애니메이션
- 가독성(글씨/버튼 크기) 개선
- 반응형 웹 레이아웃
- 카드/룰렛 배경 색상의 테마 시스템 정합성
