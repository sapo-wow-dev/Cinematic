# Tooltips: a later fill's No wait yes no longer refills the tooltip inside the game's fill (fix card)
Fix: with Fade in/out off, a quest mob's tooltip that stopped waiting on a later fill (after a corpse of its name) was refilled at once inside the game's own fill, every addon's post-call (Questie's) run a second time
Found by: audit 2026-12-09 (risk from 1948bf6d)
Code: UI/TooltipParts.lua: OnUnitTooltip
Clients: both
Base: e09c5637

## Before / after
- Before: Fade in/out off, a quest mob hovered right after a corpse of its name, its On first hover look having taken a line out: as its quest lines came on a later fill, Cinematic asked the game to fill the tooltip again from inside that fill (one wasted refill; other addons' post-calls ran twice: Questie's lines could show twice).
- After: the game's fill is left as it is and the After column's cut follows it, as before 1948bf6d. The look is the same (the After look at once). With Fade in/out on: unchanged (it fades, the refill comes from the fade's end, not inside the fill).

## Who relies on the old behavior
(`python -I Tools/audit.py refs OnUnitTooltip ShowLater linesCut RefreshData`, every hit read.)
- Players: Quest objective mobs on No wait for with Fade in/out off (0 s).
- Other features: Reveal/ShowLater (unchanged; the countdown's end still refills), /cine debug tooltipnowait's TooltipWaitState (the same).
- Other addons: Questie (its post-call ran twice on this path; now once).
- Tests that encode it: Tools/offline/tooltiplaterfillmatrix.lua (fade=off fill=later: at once, kept), tooltipnowait.lua 12a-12f (pass), Dev/TooltipNoWaitTest.lua (in game; calls RefreshData itself, not this path's count).

## States (the matrix)
Fade in/out on or off x the On first hover column's Level row (cut on the corpse's show, so linesCut, or shown); both clients. The fill kinds (first, later, carried) stay in tooltiplaterfillmatrix.
Test: Tools/offline/tooltiprefillmatrix.lua forever
Test: Tools/offline/tooltiprefillmatrix.lua retail
Test: Tools/offline/tooltiplaterfillmatrix.lua forever
Test: Tools/offline/tooltiplaterfillmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tooltip-later-fill-refill | fade=off level=cut | at once nested 1 after 0 level shown | at once nested 0 after 0 level shown |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one path (Fade in/out off, a later fill saying yes); the look is the same, one refill fewer. Cost: one FadeTime() read (3 lookups) per such fill, no garbage. Not proven offline: Questie's lines in game (the matrix counts the nested refill, not Questie's own post-call); the pending cut's timing after the show is the game's (stood in by the Show hook).
