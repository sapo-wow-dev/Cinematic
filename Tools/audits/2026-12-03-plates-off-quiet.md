# Plates: the moving flag with the Nameplates page off (fix card)
Fix: with the Nameplates page's master switch off, ns.UpdatePlates returned before the pass that sets plates.quiet, so a page turned off mid-fade read as plates fading for good (the tick's second half every tick), and the plate parts' own fade with the page off never said it was moving
Found by: audit 2026-12-03 (the second-half fades, F2)
Code: Effects.lua: ns.UpdatePlates
Clients: both
Base: e5d1e3b0

## Before / after
- Before: turn the Nameplates page off while a plate fades: Cinematic's update tick ran its second half (~0.5 ms) every tick from then on, standing still too, till a /reload. The plate parts fading with the page off (Default's parts, the target arrow) didn't count as moving.
- After: with the page off, plates count as moving only while their parts fade (ns.UpdatePlateParts' own answer), then quiet.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: Core.lua idleTick.RestMoving / RestFading read plates.quiet (the second half's pace, the tick's pace after F1); Effects.lua's own pass sets it with the page on (unchanged). plates.rollOnly cleared with the page off (the roll is the page's).
- Other addons: none.
- Tests that encode it: farnamesmatrix.lua / farnamesgatematrix.lua reset the flags (unchanged), restpacematrix.lua.

## States (the matrix)
The flag as the page left it (moving, still), the plate parts' fade with the page off (fading, settled, the real one over 4 s).
Test: Tools/offline/platesoffquietmatrix.lua forever
Test: Tools/offline/platesoffquietmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plates-off-quiet | before=moving parts=settled | moving | quiet |
| plates-off-quiet | before=moving parts=real | moving | quiet |
| plates-off-quiet | before=still parts=fading | quiet | moving |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with the Nameplates page off. Cost: none new (UpdatePlateParts already ran there; its answer is kept now). Not proven offline: the page switched off in game mid-fade (code reading + the matrix's stand-in parts).
