# Quest tracker: Show just that quest's fade counts as fading (fix card)
Fix: as the focus ended with the tracker up (hovered, a fight), the other quests faded back in (focus.othersAlpha) while the frames pass counted as settled, so the tick slowed and they stepped at the pass's quiet 0.25 s
Found by: audit 2026-12-03 (the second-half fades, F5)
Code: Frames.lua: ns.QuestFocusTick, ns.UpdateFrames (its settled)
Clients: both
Base: e5d1e3b0

## Before / after
- Before: Show just that quest on, a quest revealed alone, then you hover the tracker or a fight starts: the other quests came back in 4 steps a second.
- After: they fade back in smoothly: the pass isn't settled while they fade (ns.questFocusFading), so the tick runs it at the full pace for that fade.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: Core.lua's pace and pass timer (framesSettled false: the whole pass each tick for the fade, not the in-between steps); Support/EllesmereUI.lua and Support/QuestieTracker.lua get the same othersAlpha through their apply (unchanged).
- Other addons: EllesmereUI's and Questie's trackers (their apply, as before).
- Tests that encode it: questwalkskip.lua (walks through the others' fade: unchanged), inertframesmatrix.lua.

## States (the matrix)
The focus ending (others fading back in) or still on; the tracker up or hidden at that tick (hidden: the others jump, no fade).
Test: Tools/offline/questfocusfadematrix.lua forever
Test: Tools/offline/questfocusfadematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quest-focus-fade | focus=ending tracker=up | settled | fading |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Show just that quest on, the focus ending with the tracker up. Cost: the whole frames pass each tick for that one fade (~1.5 ms a pass, about a fade time: ~0.5 s) instead of every 0.25 s. Not proven offline: ns.UpdateFrames reading the flag (one line; the matrix reads what the focus tells it). Not in the in-game run either.
