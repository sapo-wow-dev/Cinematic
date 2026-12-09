# Tooltips: a later fill's No wait yes fades to the After look (fix card)
Fix: a quest mob's tooltip waiting (after a corpse of its name, or its quest lines on a later fill) switched to the After look at once when No wait for said yes on the later fill, unfaded even with Fade in/out on
Found by: checkup 2026-12-09 (Tools/checkups.md, 9ec7bfbb..df77aa38)
Code: UI/TooltipParts.lua: OnUnitTooltip
Clients: both
Base: 66b642aa

## Before / after
- Before: Fade in/out on, a quest mob hovered right after a corpse of its name: its tooltip jumps to the full look (lines, border) in one frame.
- After: it fades out, takes the full look and fades in, as when the countdown ends. A tooltip hidden for the moment as it's filled (the game setting it again) still takes it at once, as before; a new unit's first look too.

## Who relies on the old behavior
(`python -I Tools/audit.py refs OnUnitTooltip Reveal TooltipWaitState`, every hit read.)
- Players: those with Quest objective mobs on No wait for and Fade in/out on (0.2 s by default).
- Other features: Reveal and the countdown (unchanged); /cine debug tooltipnowait reads TooltipWaitState (after the fade: the same).
- Other addons: none.
- Tests that encode it: Tools/offline/tooltipnowait.lua 12a-12f (12c, filled while hidden: kept at once by the fallback; all pass).

## States (the matrix)
Fade in/out on or off x the fill that says yes: a new unit's first, a later one while shown, one while hidden for the moment (carried on); both clients.
Test: Tools/offline/tooltiplaterfillmatrix.lua forever
Test: Tools/offline/tooltiplaterfillmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tooltip-later-fill | fade=on fill=later | at once | fades |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the full look comes half a fade later (0.1 s by default) on that one path. Its first try left a tooltip hidden while filled with no countdown and no fade (tooltipnowait 12c caught it): the fallback gives the look at once there, pinned (fill=carried). Not proven offline: the fade's look in game (the fader's frames).
