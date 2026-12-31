# Lures: a permanent enchant, a lure read late (fix card)
Fix: Use a lure when needed never put one on a pole with a permanent enchant, and dropped a lure that had run out as failed
Found by: v2.1.84's code audit 2026-12-31 (B350, B351)
Code: Camera/Camera.lua: lure.PoleHasOne, lure.Next, the cast button's watch
Clients: forever
Base: 0b7294a0

## Before / after
- Before: any enchant on the pole, a fishing line's too, counted as a lure. How a lure went was read off the pole at the next casting click, however late: run out or walked off by then, twice, and its kind was skipped until a /reload.
- After: a permanent enchant (enchantType 1) isn't a lure. A lure whose cast began isn't a failure; one that never began (too high for your skill) still is, and twice still means the next kind.

## Who relies on the old behavior
- Players: none (off by default, new in v2.1.84).
- Other features: none; Frames.lua and UI/BuffEnding.lua skip the permanent one the same way.
- Tests that encode it: Tools/offline/fishrecast.lua (kept as it is, passes).

## States (the matrix)
What's on the pole (nothing, a permanent enchant, a lure, both), how the two lures before went (none, never began, began and gone, seen on and gone).
Test: Tools/offline/fishluresmatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| fish-lures | pole=bare tries=begun | item:6529 | item:6532 |
| fish-lures | pole=line | spell | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Forever, off by default. Not proven offline: that UNIT_SPELLCAST_START comes for a lure's cast (if it doesn't, a late read counts as before), and a permanent enchant's type on a real pole.
