# Mid-game Return-to-Lobby Confirmation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Host AppBar action becomes 「대기실로」 with a confirm dialog before aborting a mid-game session back to the waiting lobby.

**Architecture:** All behavior lives in `GamePlayScaffold`. The host taps AppBar 「대기실로」 → `showDialog` → only on confirm call the existing `onEndGame` callback (unchanged per-game `updateStatus(waiting)`). `GameResultPanel` is out of scope and keeps immediate return.

**Tech Stack:** Flutter, `flutter_test`, existing `GamePlayScaffold` + `game_play_scaffold_test.dart`.

**Spec:** `docs/superpowers/specs/2026-07-30-midgame-return-to-lobby-design.md`

## Global Constraints

- Dialog message verbatim: `게임을 중단하고 대기실로 돌아갈까요?`
- Dialog actions: `취소` / `확인`
- AppBar host label: `대기실로` (replace `게임 종료`)
- Confirm only on AppBar mid-game abort; do not wrap `GameResultPanel`
- Do not change individual game screens' `returnToLobby` / `onEndGame` wiring
- Keep `VoidCallback onEndGame` API unchanged

## File map

| File | Role |
|------|------|
| `lib/src/game/ui/game_play_scaffold.dart` | Relabel + confirm before `onEndGame` |
| `test/src/game/ui/game_play_scaffold_test.dart` | Host-only, cancel, confirm coverage |

No new files. No per-game screen edits.

---

### Task 1: Failing tests for confirm / cancel / label

**Files:**
- Modify: `test/src/game/ui/game_play_scaffold_test.dart`
- Modify (later): `lib/src/game/ui/game_play_scaffold.dart`

**Interfaces:**
- Consumes: `GamePlayScaffold({ gameId, title, isHost, onEndGame, body })`
- Produces: Tests that expect AppBar text `대기실로`, dialog copy, and `onEndGame` only after confirm

- [x] **Step 1: Replace the host end-game test with failing expectations**

Update `test/src/game/ui/game_play_scaffold_test.dart`. Keep the existing `pump` helper. Replace the test named `only the host gets the end-game action` with these three tests (or one combined host/non-host test plus cancel/confirm):

```dart
testWidgets('only the host gets the 대기실로 action', (tester) async {
  await pump(tester, isHost: true);
  expect(find.text('대기실로'), findsOneWidget);
  expect(find.text('게임 종료'), findsNothing);

  await pump(tester, isHost: false);
  expect(find.text('대기실로'), findsNothing);
});

testWidgets('cancelling 대기실로 keeps the game and does not call onEndGame', (tester) async {
  var ended = false;
  await pump(tester, isHost: true, onEndGame: () => ended = true);

  await tester.tap(find.text('대기실로'));
  await tester.pumpAndSettle();

  expect(find.text('게임을 중단하고 대기실로 돌아갈까요?'), findsOneWidget);
  await tester.tap(find.text('취소'));
  await tester.pumpAndSettle();

  expect(ended, isFalse);
  expect(find.text('게임 본문'), findsOneWidget);
});

testWidgets('confirming 대기실로 calls onEndGame', (tester) async {
  var ended = false;
  await pump(tester, isHost: true, onEndGame: () => ended = true);

  await tester.tap(find.text('대기실로'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('확인'));
  await tester.pumpAndSettle();

  expect(ended, isTrue);
});
```

Also keep the existing `opens the manual from the play app bar` test unchanged.

- [ ] **Step 2: Run tests to verify they fail**

Run:

```bash
flutter test test/src/game/ui/game_play_scaffold_test.dart
```

Expected: FAIL — still finds `게임 종료` / no dialog / `onEndGame` fires immediately on tap.

- [ ] **Step 3: Implement confirm + relabel in GamePlayScaffold**

Modify `lib/src/game/ui/game_play_scaffold.dart` host action only:

```dart
if (isHost)
  TextButton(
    onPressed: () async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: const Text('게임을 중단하고 대기실로 돌아갈까요?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('취소'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('확인'),
            ),
          ],
        ),
      );
      if (confirmed == true) onEndGame();
    },
    child: const Text('대기실로'),
  ),
```

Optionally update the class dartdoc from `host end-game` to `host return-to-lobby` for accuracy.

Do **not** change `GamePlayLayout`, `onEndGame` type, or any `*_screen.dart`.

- [ ] **Step 4: Run tests to verify they pass**

Run:

```bash
flutter test test/src/game/ui/game_play_scaffold_test.dart
```

Expected: All tests PASS.

- [ ] **Step 5: Quick grep regression check**

Run:

```bash
rg "게임 종료" lib/src/game/ui/game_play_scaffold.dart test/src/game/ui/game_play_scaffold_test.dart
```

Expected: no matches (label fully migrated in scaffold + its tests).

- [ ] **Step 6: Commit**

```bash
git add lib/src/game/ui/game_play_scaffold.dart test/src/game/ui/game_play_scaffold_test.dart
git commit -m "feat: confirm before host returns mid-game to lobby"
```

---

### Task 2: Spec coverage smoke (optional but recommended)

**Files:** none new — run existing suite that already uses `GamePlayScaffold`

**Interfaces:**
- Consumes: unchanged game screens that pass `onEndGame: returnToLobby`

- [ ] **Step 1: Run a representative play-screen test file**

Pick one existing screen test that pumps a play scaffold with host (if any), or rely on Task 1. At minimum:

```bash
flutter test test/src/game/ui/
```

Expected: PASS. If any test still taps `게임 종료`, update that finder to `대기실로` and assert the dialog path if it was simulating host abort.

- [ ] **Step 2: Commit only if test finders needed updating**

```bash
git add test/
git commit -m "test: update host abort finders to 대기실로 confirm flow"
```

Skip this commit if nothing changed.

---

## Spec coverage checklist

| Spec requirement | Task |
|------------------|------|
| AppBar label `대기실로` | Task 1 |
| Confirm dialog copy + 취소/확인 | Task 1 |
| Confirm → `onEndGame` | Task 1 |
| Cancel → no `onEndGame` | Task 1 |
| Host-only | Task 1 |
| `GameResultPanel` unchanged | Out of code changes (explicit non-touch) |
| No per-game screen edits | Task 1 constraint |

## Self-review notes

- No placeholders; dialog strings match the spec verbatim.
- `onEndGame` remains `VoidCallback`; dialog is local to the scaffold.
- Existing test that tapped `게임 종료` is replaced in Task 1 so the suite does not leave a stale finder.
