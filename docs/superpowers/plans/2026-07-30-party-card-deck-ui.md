# 파티 카드 덱 UI Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans or implement inline task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Unify shell and all playable games on the party card-deck visual system, with an always-visible in-play game summary.

**Architecture:** Remap `ThemeData`, add shell widgets, extend `GamePlayScaffold` with `GameDescriptionBar`, migrate remaining play screens onto that scaffold.

**Tech Stack:** Flutter, Riverpod, existing `game_rules_data.dart` manuals

## Global Constraints

- Keep `AppThemeId` enum values (`neonParty`, `minimalClean`) for profile compatibility
- Do not change Firestore schemas or game rules
- In-play screens always show `GameManual.summary` via description bar
- Wide layouts: center content, maxWidth ~480

---

### Task 1: Theme remap + description bar

**Files:**
- Modify: `lib/src/theme/app_theme.dart`
- Create: `lib/src/game/ui/game_description_bar.dart`
- Modify: `lib/src/game/ui/game_play_scaffold.dart`
- Test: `test/src/game/ui/game_description_bar_test.dart`

- [ ] Remap colors to Paper/Ink/Stamp/Teal/Felt/Navy; theme AppBar, OutlinedButton, InputDecoration, Chip
- [ ] Add `GameDescriptionBar` reading `gameManualFor(gameId)`
- [ ] Wire description bar into `GamePlayScaffold` under AppBar
- [ ] Widget test for summary text
- [ ] Commit

### Task 2: Shell widgets + shell screens

**Files:**
- Create: `lib/src/widgets/app_page.dart`, `stamp_button.dart`, `section_label.dart`
- Modify: login/home/create/join/lobby/category/type/profile/rules screens

- [ ] Add shared widgets
- [ ] Apply to shell screens with Stamp CTA pattern
- [ ] Fix broken widget tests
- [ ] Commit

### Task 3: Migrate remaining play screens

**Files:** All `*_screen.dart` under `lib/src/game/` still using raw `Scaffold`

- [ ] Replace with `GamePlayScaffold` + `GameResultPanel` where finished
- [ ] Ensure every playable id passes `gameId` so description shows
- [ ] Settings screens: AppBar rules action + paper padding consistency
- [ ] Run `flutter test`
- [ ] Commit
