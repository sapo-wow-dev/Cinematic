# Hover Group key: the first press shows hidden frames (fix card)
Fix: a group's Hide/show key hid frames that were hidden already on its first press, for Party, Chat and Cooldowns: a row with nothing of it here counted as up.
Found by: audit 2026-12-28 (Frames.lua)
Code: Frames.lua: RowThere (new), RowUp, ToggleGroup
Clients: both
Base: 21a3f6f1

## Before / after
- Before: chat faded, its group's key pressed once after a reload: "Chat hidden by its key", nothing appears and the mouse no longer brings it up. A second press shows it.
- After: the first press shows it. A group with a row up still hides first.

## Who relies on the old behavior
- Players: a key's state is saved only as pressed; none moves.
- Other features: a row's own key (ToggleFrameKey) keeps the old answer: none managed = up. Key groups go the same way as Hover Groups.
- Tests: Dev/PinFrameTest.lua expects "first press shows" (Action bars 1-3); Tools/offline/groupkey.lua, spellbookgroupmatrix.lua kept.

## States (the matrix)
the group (chat, party, bars), its frames faded, one up or let go, their section on or off, the frames pass resting, the game's frames drawn or not there.
Test: Tools/offline/groupkeyfirstmatrix.lua forever
Test: Tools/offline/groupkeyfirstmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| groupkey-first | group=bars frames=faded rest=no there=none | hide | show |
| groupkey-first | group=bars frames=letgo rest=no there=none | hide | show |
| groupkey-first | group=chat frames=faded rest=no there=none | hide | show |
| groupkey-first | group=chat frames=letgo page=on rest=no there=none | hide | show |
| groupkey-first | group=party frames=faded page=on rest=no | hide | show |
| groupkey-first | group=party frames=letgo page=on rest=no | hide | show |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: runs on a key press only. Not proven offline: real chat and party frames in game.
