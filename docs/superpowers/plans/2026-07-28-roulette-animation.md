# 룰렛 애니메이션 구현 계획 (Plan 11)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 룰렛 화면에 실제 애니메이션을 추가한다. 현재 "서스펜스" 상태는 정적인 "두구두구두구..." 텍스트만 보여주고, 결과 공개는 즉시(애니메이션 없이) 전환된다. 이전 디자인 브레인스토밍 세션(`docs/superpowers/specs/2026-07-27-visual-redesign-and-branding-design.md` 6절)에서 확정된 "중간 강도, `ease-in-out`, 통통 튀는(overshoot) 효과 없음, 룰렛의 두구두구두구 이후 결과 공개도 같은 톤(과하지 않은, 또렷한 전환)" 원칙을 반영한다.

**Architecture:** 서스펜스 2초 구간 동안 참가자 닉네임을 빠르게 순환 표시하는 "슬롯머신" 효과를 추가하고(이미 알고 있는 실제 당첨자로 정확히 착지), idle/서스펜스/결과공개 상태 전환 전체를 `AnimatedSwitcher`(0.4초, `Curves.easeInOut`, 기본 페이드 전환 — overshoot 없음)로 감싸 또렷하지만 과하지 않은 전환을 만든다. 새 위젯 파일이나 데이터 모델은 추가하지 않는다 — `RouletteScreen` 한 파일 내의 상태/렌더링만 확장한다.

**Tech Stack:** Flutter (기존과 동일, 신규 패키지 없음). `AnimatedSwitcher`/`Curves`는 `package:flutter/material.dart`에 이미 포함되어 있다.

## Global Constraints

- 서스펜스 총 지속 시간(2초, 1초 간격 2틱)은 **바꾸지 않는다** — 기존 `_suspenseTimer` 틱 로직은 그대로 유지하고, 그 위에 순환 표시용 타이머만 추가한다.
- 순환 표시는 이미 Firestore에 기록된 실제 당첨자(`round.resultNickname`)로 **정확히 착지**해야 한다 — 순환 도중 보여주는 이름들은 장식일 뿐, 서스펜스가 끝나는 순간 반드시 진짜 당첨자 이름과 정확히 일치해야 한다.
- 기존 "두구두구두구..." 텍스트와 🎲 이모지(Plan 10에서 추가됨)는 **그대로 유지**한다 — 새 순환 표시는 그 아래에 추가로 보여준다. 결과 공개 화면의 "당첨: {닉네임}" 문구와 🎉 이모지도 그대로 유지한다.
- 전환 애니메이션은 `Duration(milliseconds: 400)` + `Curves.easeInOut`을 사용한다 — 통통 튀는(overshoot/bounce) 커브는 쓰지 않는다.
- 순환 표시용 타이머(`_spinCycleTimer`)는 서스펜스 종료 시점과 `dispose()` 양쪽에서 반드시 취소해야 한다 — 취소하지 않으면 `flutter test`가 "pending timer" 오류로 실패한다.

## File Structure

**Modify:**
- `lib/src/game/roulette_screen.dart` — `_RouletteScreenState`에 순환 표시 타이머/상태 추가, `build()`에 `AnimatedSwitcher` 적용
- `test/src/game/roulette_screen_test.dart` — 순환 표시가 실제 당첨자로 착지하는지 검증하는 테스트 추가

---

### Task 1: 룰렛 서스펜스 순환 애니메이션 + 전환 애니메이션

**Files:**
- Modify: `lib/src/game/roulette_screen.dart`
- Modify: `test/src/game/roulette_screen_test.dart`

**Interfaces:**
- Consumes: `roomParticipantsProvider` (기존, `lib/src/room/room_providers.dart`) — `StreamProvider.family<List<Participant>, String>`. `Participant.nickname`은 `lib/src/room/participant.dart`에 정의됨(기존).
- Produces: 없음

- [ ] **Step 1: 실패하는 테스트 추가**

`test/src/game/roulette_screen_test.dart`의 `main()` 안, 마지막 테스트가 끝나는 `}` 바로 다음(파일 끝, `main()`을 닫는 `}` 이전)에 추가:

```dart

  testWidgets('suspense phase shows a spinning name that settles on the actual winner',
      (tester) async {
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

    final showingHost = find.text('방장').evaluate().isNotEmpty;
    final showingGuest = find.text('참가자').evaluate().isNotEmpty;
    expect(showingHost || showingGuest, isTrue);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    final winnerNickname = gameSnapshot.get('resultNickname') as String;

    expect(find.text('당첨: $winnerNickname'), findsOneWidget);
  });
}
```

이 코드는 파일의 마지막 `}`(main을 닫는 중괄호)까지 포함한다 — 기존 마지막 `}`를 이 블록으로 교체하는 것이다.

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/roulette_screen_test.dart
```

Expected: 새 테스트가 FAIL — 마지막 `expect(find.text('당첨: $winnerNickname'), findsOneWidget)`는 통과할 수 있지만(기존 로직으로도), 이 단계에서는 순환 표시 위젯 자체가 없으므로 `showingHost || showingGuest` 판정이 우연에 의존하지 않고 명확히 실패하는지 확인한다. (참가자 닉네임 텍스트는 현재 코드에 전혀 렌더링되지 않으므로 `showingHost`와 `showingGuest`가 모두 `false`가 되어 FAIL한다.)

- [ ] **Step 3: `_RouletteScreenState`에 순환 표시 상태/타이머 추가**

`lib/src/game/roulette_screen.dart`에서 다음 코드를:

```dart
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
```

다음으로 교체:

```dart
class _RouletteScreenState extends ConsumerState<RouletteScreen> {
  Timer? _suspenseTimer;
  int? _suspenseTicksRemaining;
  int? _suspenseForRoundIndex;
  Timer? _spinCycleTimer;
  String? _spinDisplayName;

  @override
  void dispose() {
    _suspenseTimer?.cancel();
    _spinCycleTimer?.cancel();
    super.dispose();
  }

  void _startSuspense(int roundIndex, String winnerNickname, List<String> candidateNicknames) {
    if (_suspenseForRoundIndex == roundIndex) return;
    _suspenseTimer?.cancel();
    _spinCycleTimer?.cancel();
    _suspenseForRoundIndex = roundIndex;
    _suspenseTicksRemaining = 2;

    final names = candidateNicknames.isEmpty ? [winnerNickname] : candidateNicknames;
    var cycleIndex = 0;
    _spinDisplayName = names[cycleIndex];
    _spinCycleTimer = Timer.periodic(const Duration(milliseconds: 150), (_) {
      cycleIndex = (cycleIndex + 1) % names.length;
      setState(() => _spinDisplayName = names[cycleIndex]);
    });

    _suspenseTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        _suspenseTicksRemaining = (_suspenseTicksRemaining ?? 0) - 1;
      });
      if (_suspenseTicksRemaining! <= 0) {
        _suspenseTimer?.cancel();
        _spinCycleTimer?.cancel();
        setState(() => _spinDisplayName = winnerNickname);
      }
    });
  }
```

- [ ] **Step 4: `ref.listen` 콜백에서 당첨자/참가자 목록을 `_startSuspense`에 전달**

`lib/src/game/roulette_screen.dart`에서 다음 코드를:

```dart
    ref.listen(rouletteRoundProvider(widget.code), (previous, next) {
      final round = next.value;
      if (round != null && round.phase == RoulettePhase.revealed) {
        _startSuspense(round.roundIndex);
      }
    });
```

다음으로 교체:

```dart
    ref.listen(rouletteRoundProvider(widget.code), (previous, next) {
      final round = next.value;
      if (round != null && round.phase == RoulettePhase.revealed && round.resultNickname != null) {
        final participants = ref.read(roomParticipantsProvider(widget.code)).value ?? const [];
        final candidateNicknames = participants.map((p) => p.nickname).toList();
        _startSuspense(round.roundIndex, round.resultNickname!, candidateNicknames);
      }
    });
```

- [ ] **Step 5: `build()`의 body를 `AnimatedSwitcher`로 감싸고 순환 표시 위젯 추가**

`lib/src/game/roulette_screen.dart`에서 다음 코드를:

```dart
      body: roundAsync.when(
        data: (round) {
          if (round == null) return const Center(child: CircularProgressIndicator());
          if (round.phase == RoulettePhase.idle) {
            return _IdleView(code: widget.code);
          }
          final showingSuspense = _suspenseForRoundIndex == round.roundIndex &&
              (_suspenseTicksRemaining ?? 0) > 0;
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
          return _RevealedView(code: widget.code, round: round);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) {
          debugPrint('RouletteScreen error: $error');
          return Center(child: Text('오류: $error'));
        },
      ),
```

다음으로 교체:

```dart
      body: roundAsync.when(
        data: (round) {
          if (round == null) return const Center(child: CircularProgressIndicator());

          final Widget child;
          final String childKey;
          if (round.phase == RoulettePhase.idle) {
            child = _IdleView(code: widget.code);
            childKey = 'idle';
          } else {
            final showingSuspense = _suspenseForRoundIndex == round.roundIndex &&
                (_suspenseTicksRemaining ?? 0) > 0;
            if (showingSuspense) {
              child = Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🎲', style: TextStyle(fontSize: 48)),
                    const SizedBox(height: 8),
                    const Text('두구두구두구...'),
                    const SizedBox(height: 16),
                    if (_spinDisplayName != null)
                      Text(
                        _spinDisplayName!,
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                      ),
                  ],
                ),
              );
              childKey = 'suspense-${round.roundIndex}';
            } else {
              child = _RevealedView(code: widget.code, round: round);
              childKey = 'revealed-${round.roundIndex}';
            }
          }

          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            switchInCurve: Curves.easeInOut,
            switchOutCurve: Curves.easeInOut,
            child: KeyedSubtree(key: ValueKey(childKey), child: child),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) {
          debugPrint('RouletteScreen error: $error');
          return Center(child: Text('오류: $error'));
        },
      ),
```

- [ ] **Step 6: 테스트 통과 확인**

```bash
flutter test test/src/game/roulette_screen_test.dart
```

Expected: PASS (전체 통과, "pending timer" 오류 없음)

- [ ] **Step 7: 전체 테스트 스위트 실행 및 정적 분석**

```bash
flutter test
flutter analyze
```

Expected: 모든 테스트 PASS, 새로운 경고 없음

- [ ] **Step 8: 커밋**

```bash
git add lib/src/game/roulette_screen.dart test/src/game/roulette_screen_test.dart
git commit -m "feat: animate roulette suspense (name spin) and phase transitions"
```

---

### Task 2: 수동 검증 (실제 브라우저)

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

참가자 2명 이상인 방에서 룰렛 게임을 시작하고 "돌리기"를 누른다. 서스펜스 구간(2초) 동안 참가자 닉네임이 빠르게 순환 표시되다가, 결과 공개 시점에 실제 당첨자 이름과 정확히 일치하는지 확인한다. idle→서스펜스, 서스펜스→결과공개 전환이 즉시 뚝 끊기지 않고 부드럽게 페이드되는지 확인한다(통통 튀는 효과 없이, 또렷하게). "다음 라운드"를 눌러 새 라운드에서도 애니메이션이 반복되는지 확인한다.

---

## 다음 계획 (범위 밖)

- 카드뽑기 카드 공개 뒤집기(flip) 애니메이션 (게임 요소 애니메이션의 남은 부분)
- 가독성(글씨/버튼 크기) 개선
- 반응형 웹 레이아웃
