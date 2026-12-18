# Frames: a frame under the mouse takes clicks while it fades in (fix card)
Fix: 7d5d761e made a frame fading in take no clicks until it arrived (1.5 s by default), so the first 3-4 clicks on a hovered action bar went to the world (a player's report, B93).
Found by: player case (2026-12-18)
Code: Frames.lua: ClicksWanted (entry.hoverUp), the frames pass sets entry.hoverUp next to entry.dirtyTarget
Clients: both
Base: 86063923

## Before / after
- Before: hidden, fading in, fading out to hidden: no clicks, even with the mouse on the frame coming up.
- After: the same, except a frame the mouse is on (or a hover group holds up) and that is coming up (target above 0) takes clicks from its first alpha above 0. Hidden at 0 still takes none (hover brings it up in the same pass).

## Who relies on the old behavior
- Players: no saved setting changes. A frame revealed by the mouse is clickable at once; a frame hidden or fading with no mouse on it still lets clicks through.
- Other features: hover reveal unchanged (cursor box probe); Opacity while hidden, Edit Mode, fights unchanged.

## States (the matrix)
Test: Tools/offline/clickthroughmatrix.lua forever
Test: Tools/offline/clickthroughmatrix.lua retail
In game: Dev/ClickThroughTest.lua hover step (/cine debug clickthrough).

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| click-through | fade=hoverin (new state: mouse on it, 0.3 of 1) faint=no editmode=off | clicks off | clicks on |

(7 cells per client: one per group; the state is new, so only the old code's answer changes.)

## Expectations changed
none

## Risk
low: one table field per frame in the pass, one compare in ClicksWanted. Not run in game yet: a real click on a hovered bar.
