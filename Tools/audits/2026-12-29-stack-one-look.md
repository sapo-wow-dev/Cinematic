# Shoulder Cam, Follow HUD: one whole look a frame as the game lays its stack out (fix card)
Fix: at a pull the game lays its bottom stack out many times in one frame, and each time was a whole look of the followed frames.
Found by: /perf 2026-12-29 (Tools/perf/reports/forever-2026-12-29-0742.md: 568 looks in 120 s, in bursts)
Code: Camera/ShoulderCam.lua: followRest.AtOnce, PutAgain, NoteLaid, StackAt
Clients: both
Base: 35f34219

## Before / after
- Before: frames may drop as a fight starts; the followed frames were in the right place.
- After: the same places. The frame's first layout gets the whole look, the later ones only put each frame back by what is on it. Anything changed in between (a frame come or gone, another place, the stack or the camera moved, your target): a whole look again. ns.perfOld.stackLooks: as before.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: the 2026-12-13 flicker fix (cbe0d185) rests on the look at each layout: kept, a put-back at each.
- Other addons: none.
- Tests that encode it: shoulderdrivematrix stack-laid (unchanged, passes), followtest dips.

## States (the matrix)
eight layouts in one frame, one thing changed before the fifth: nothing, a frame shown, hidden, placed elsewhere, the stack moved, a zoom, yourself targeted, a frame locked in a fight, a frame unticked earlier.
Test: Tools/offline/shoulderdrivematrix.lua forever
Test: Tools/offline/shoulderdrivematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| stack-rounds | change=self | * | * |

(Yourself targeted in the middle of such a frame: the glide home was moved on by a frame at each layout, 4 steps in one; now at its own pace, as shoulder-drive's change=self has always been pinned.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: a state the put-back does not compare would leave a followed frame on its last slide for one frame; the next frame's look, still asked for, puts it right. In game: rounds, same places old and new (qd905); a one-frame jump as a cast starts is older (qdd67: old code 1 frame, new 0).
