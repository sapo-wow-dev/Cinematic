# Frames: the pass rests while the now-and-then frames are hidden (fix card)
Fix: with every HUD row Always, the frames' pass never rested: the damaged gear figure's row (rule "not camera") and the frames with no row of their own (possess bar, Forever's quest timer, retail's queue eye) counted as able to fade even while the game hid them
Found by: prerelease 2026-12-11 (inertframesmatrix's pins; Tools/sim's bench with the game's own frames)
Code: Frames.lua: RowsCouldFade (ns.AnyRowFades), Away, RowAway, NOW_AND_THEN, ns.FramesPassWanted, ns.UpdateFrames (entry.snapTo)
Clients: both
Base: d45a83e3

## Before / after
- Before: a player with every HUD row on Always paid for the frames' pass, scan and wake events all the time, though nothing could fade. (Since the pass could rest at all, 2026-12-03: the possess bar alone kept it awake on both clients.)
- After: the same screens. The pass rests while the game hides those four frames, wakes as one shows (its OnShow), and rests again as it hides. Shown in CineMode while resting, the frame goes to where it belongs on the first pass, not faded out from full.

## Who relies on the old behavior
(`python -I Tools/audit.py refs FramesPassWanted AnyRowFades PossessActionBar QueueStatusButton QuestTimerFrame DurabilityFrame`.)
- Players: only those with every row Always, the Swing timer's two fade options off and no added frames. Anyone with one fading row: the pass as before.
- Other features: the tick (Core.lua) asks ns.FramesPassWanted as before. FadeDetached.lua reads ns.framesResting, now really true for these players.
- Other addons: DaylightUI, ElvUI and ForeverImmersion move or hold some of these frames: one left to another addon (ns.FrameYieldedTo, leftAlone, ignoredFrames) doesn't wake the pass. A parent of theirs hidden counts as hidden (IsVisible, what OnShow and OnHide go by).
- Tests that encode it: inertframesmatrix (its rows=always pins, failing since bfa485cd, pass again), calmhealthymatrix, barsfadeagainmatrix, hiddenalpha, durabilitypage, durabilitysectionmatrix, flarehover.

## States (the matrix)
The frame (four on Forever, three on retail), rows fading or every row Always, CineMode on or off, a camera playing or not, hidden then shown then hidden; the frame's section off, where a section holds its group.
Test: Tools/offline/inertframesmatrix.lua forever
Test: Tools/offline/inertframesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| frames-cost | rows=always immersive=off | * | pass=no held=no woken=no probe=skipped |
| now-and-then-cost | rows=always | before=yes up=yes after=yes | * |
| now-and-then-section | rows=always what=cost | before=yes up=yes after=yes | before=no up=no after=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: only a player with every HUD row Always could notice, but on the bench these players' pass never rested before, so the rest itself is new to them in game. Pinned: what's seen is the same in every cell.
Proven in game (Forever, q102d 2026-12-12, Dev/FramesRestTest.lua, the figure): rests, wakes with no flash, rests again.
Not proven: retail in game; the hooks on PossessActionBar in a fight.
Found with this, its own card (2026-12-12-section-gate-shared-groups.md): the possess bar, retail's queue eye and the quest timer faded with their section's Show in switch off.
