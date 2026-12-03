# Plates: Default's colors fading keep the plates' pass going (fix card)
Fix: ns.UpdatePlateParts eased Default's colors (levels.KindColors) in and out but left them out of its "something changed" answer, so with nothing else moving the plates' pass rested and the colors stopped part way
Found by: audit 2026-12-03 (the second-half fades, F4)
Code: Plates/PlateParts.lua: ns.UpdatePlateParts
Clients: both
Base: e5d1e3b0

## Before / after
- Before: Default's plate colors (Nameplate Style's Colors) coming or going by their Show in row could stop part way in CineMode, the plates' pass resting (plates.quiet), till its next timed look (up to a second or two).
- After: while they fade the pass keeps running (and with the second-half fades fix, at the full pace), like the parts beside them.

## Who relies on the old behavior
- Players: nothing saved; the colors reach their level as they should.
- Other features: Effects.lua's plates pass (plates.quiet from this answer); kindParts.idle (false while the colors fade: the part loops run then, as for any part fading).
- Other addons: none.
- Tests that encode it: platepartsidlematrix.lua (0 cells changed), platekindcolors.lua, platekindfadematrix.lua (a bar's gradient, not this level).

## States (the matrix)
The colors' wanted level (just flipped in, out, or settled), the Nameplates page on or off.
Test: Tools/offline/platecolorsfadematrix.lua forever
Test: Tools/offline/platecolorsfadematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-colors-fade | colours=fadeIn | same | changed |
| plate-colors-fade | colours=fadeOut | same | changed |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only while the colors fade (a fade time). Cost: the plates' pass each tick for that fade (as for any part's), not between. Not proven offline: the colors on real plates (the matrix reads the pass's answer).
