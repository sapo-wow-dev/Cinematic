# Roll Vision opened by yourself with CineMode off (fix card)
Fix: Try it, Move and /cine rolls said "Turn on the loot roll window first" with Roll Vision on, set to CineMode only and CineMode off
Found by: a player's report (B200), 2026-12-26, v2.1.74
Code: Visions/RollWindow.lua: SwitchOn (new), RefreshRollWindow, TestRollWindow, Hold; Slash.lua: /cine rolls
Clients: both
Base: d74c3a2a

## Before / after
- Before: the message, and nothing opened. One you had opened closed as CineMode went off.
- After: it opens whenever the page's switch is on, and stays till you close it. Real drops still wait for CineMode.

## Who relies on the old behavior
- Players: none known. Every Roll Vision set to CineMode only (the default) gets this.
- Other features: Studio's Roll Vision scene opens the test the same way, so it comes up too. Edit Mode's own is as before.
- Other addons: none (Support/ asks ns.Setting("rollWindow"), as before).
- Tests that encode it: rolllooks.lua's "Roll Vision off: nothing held", kept.

## States (the matrix)
How it's opened (or a drop by itself), the switch, Always or CineMode only, CineMode, and what comes next.
Test: Tools/offline/rollaskedmatrix.lua forever
Test: Tools/offline/rollaskedmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| roll-asked | switch=on tick=cinemode cine=off | down, turn it on first | up |
| roll-asked | switch=on tick=cinemode cine=on next=cineoff | down | up |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only what you open yourself. Not proven offline: the real window in the game.
