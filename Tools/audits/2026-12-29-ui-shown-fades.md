# CineMode: frames faded again as the UI comes back (fix card)
Fix: after a CineShot (or Alt+Z) the Cooldown Manager's bars stayed up in CineMode for up to 5 s
Found by: audit 2026-12-29 (the user picked it)
Code: UI/HideUI.lua: UIParent's OnShow
Clients: both
Base: 7cb91f07

## Before / after
- Before: the game sets the frames it lays out itself at full alpha as the UI shows; ours found it at the frames pass's 5 s timer.
- After: the pass runs at once.

## Who relies on the old behavior
- Players: none
- Other features: the frames pass (Core.lua), the cooldown icons (ns.readyPace.due)
- Other addons: none found.
- Tests that encode it: none

## States (the matrix)
In a fight or not; the UI comes back or was never hidden.
Test: Tools/offline/uishownmatrix.lua forever
Test: Tools/offline/uishownmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| ui-shown | ui=comes back | at its timer | at once |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one pass sooner. In game (q5b90, Forever): the game does bring three of the four bars up as the UI returns, and none was seen up after.
Cost: one frames pass (a few ms) each time the UI comes back; nothing a frame.
