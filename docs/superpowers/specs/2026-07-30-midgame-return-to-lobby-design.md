# Mid-game host return-to-lobby confirmation

**Date:** 2026-07-30  
**Status:** Approved in chat; awaiting file review

## Problem

Hosts need a clear way to abort a game mid-play and return everyone to the waiting lobby, without accidental taps. The AppBar already calls `onEndGame` → `updateStatus(waiting)`, but the label (`게임 종료`) is ambiguous and there is no confirmation.

## Decision

Handle confirmation and labeling only in `GamePlayScaffold` (Approach A). Do not change per-game `returnToLobby` handlers or the end-of-game `GameResultPanel` button.

## Behavior

| Actor | Control | Behavior |
|-------|---------|----------|
| Host | AppBar **대기실로** | Show confirm dialog; on confirm call `onEndGame`; on cancel stay in game |
| Non-host | — | No AppBar return control (unchanged) |
| Host | `GameResultPanel` **대기실로** | Immediate `onReturnToLobby` (no dialog) |

### Dialog copy

- Message: `게임을 중단하고 대기실로 돌아갈까요?`
- Actions: `취소` / `확인` (same pattern as lobby leave/delete confirms)

### After confirm

Existing flow: `onEndGame` → `RoomRepository.updateStatus(code, RoomStatus.waiting)` → `RoomLobbyScreen` shows waiting lobby for all clients watching the room stream.

## Scope

**In**

- Relabel AppBar host action from `게임 종료` to `대기실로`
- Wrap AppBar action with confirmation dialog in `GamePlayScaffold`
- Widget test covering confirm vs cancel

**Out**

- Per-game screen changes
- Game selector permission to abort
- Cleaning up in-progress game documents on abort (status flip only, as today)
- Changing `GameResultPanel` confirm behavior

## Implementation sketch

`GamePlayScaffold` AppBar host action becomes async:

1. `showDialog<bool>` with the message above  
2. If `true`, invoke `onEndGame`  
3. If `false` / dismiss, do nothing  

Reuse the existing `VoidCallback onEndGame` API so individual game screens stay untouched.

## Tests

- With app theme + host: tapping AppBar `대기실로` shows the dialog; cancel leaves room status `playing` (or does not call end); confirm triggers the callback / waiting status.
- Prefer extending an existing game play scaffold / lobby-adjacent widget test rather than duplicating every game screen.

## Non-goals / notes

- Button remains host-only via existing `isHost` flag.
- No visual redesign beyond label text; keep `TextButton` in AppBar actions.
