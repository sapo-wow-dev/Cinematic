# Gamepad button held: the frames pass no longer runs every tick (fix card)
Fix: holding a button that shows the bars ran the whole frames pass every tick, though the bars were up and nothing changed.
Found by: audit 2026-12-28 (Frames.lua)
Code: Frames.lua: the "Gamepad watch" section
Clients: both (Forever has the gamepad bars)
Base: 21a3f6f1

## Before / after
- Before: bars up while held; the whole pass each tick.
- After: bars up while held, gone as before after letting go; a pass only as the reveal's last read end comes due.

## Who relies on the old behavior
- Players: only the frame rate.
- Other features: the first press still wakes the pass itself (CheckPendingPress). Nothing reads "gamepad held".

## States (the matrix)
a trigger, the left stick or no button; Reveal on press on or off; a short or long stay.
Test: Tools/offline/gamepadheldmatrix.lua forever
Test: Tools/offline/gamepadheldmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| gamepad-held | button=trigger press=on | before=down held=up passes=many after=down | before=down held=up passes=few after=down |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low. Not measured in game: the ms saved.
