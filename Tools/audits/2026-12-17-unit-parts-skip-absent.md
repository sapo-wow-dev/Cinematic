# Unit frame parts: parts a frame has no regions for are not asked (fix card)
Fix: a target change applied every unit frame's parts from scratch, 1.1 to 3.1 ms in one frame: for each of ~100 parts its key, Style override, rule and facts were worked out before the frame was asked whether it has the part at all. Perf only, for anyone with Unit Frames rows.
Found by: /perf 2026-12-17 (forever recording 13:01; Tools/perf/ledger.md)
Code: Frames.lua: ns.ApplyUnitFrameParts (the part loop).
Clients: both
Base: 5fed90e9

## Before / after
- Before: every part of every unit frame, whether or not the frame has it (about 40% of them have no paths on their frame), got its key, Style override, FRAMES.Hidden (rule and facts) and RuleTest.
- After: a part with no paths on that frame is left out before any of that. Art is always worked out (the theme's ring and plate go by it). With ns.perfOld.partsAll set the old loop runs, for the tests.
- Player-visible: nothing shown or hidden changes. One internal difference: an unticked or ruled row of a part the frame has no regions for no longer sets FRAMES.dynamic, so the 0.25 s unit parts facts watcher stays asleep for it (it re-applied on every facts change for no region at all).

## Who relies on the old behavior
(`python -I Tools/audit.py refs ApplyUnitFrameParts FRAMES.dynamic`)
- Players: anyone with Unit Frames rows; same parts hidden and shown. Settings, profiles and saved rows are untouched.
- Other features: FRAMES.dynamic is read only by the unit parts watcher (Frames.lua WakeUnitPartsLoop gate and its loop) and the Why window's own FRAMES.Hidden calls (ns.UnitPartsWhy asks Hidden itself, not through the apply). The theme art (ns.UnitThemeArt) reads artHide/artKeep/artRuled, which Art still gives.
- Other addons: none in Support/.
- Tests that encode it: Tools/offline/heldpartsmatrix.lua, heldpartsletgo.lua, parthold.lua, unitpartstarget.lua, threatpercentmatrix.lua, threatpercentkit.lua (all pass unchanged).

## States (the matrix)
The HUD page's unit frames switch (on/off) x the addon (on/off) x the portrait's row (ticked/not) x the row of a part the frame has no regions for (ticked/not). 16 cells per client; each says if the portrait is shown and whether the facts watcher is awake.
Test: Tools/offline/unitpartsskipmatrix.lua forever
Test: Tools/offline/unitpartsskipmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| unitparts-skip-absent | page=on addon=on portrait=on absent=off | shown awake | shown asleep |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the same parts are hidden in every cell (pinned both clients), and the one changed cell is internal (the watcher no longer wakes for a part with no region). Not proven offline: the real frames' tables (how many parts are skipped, the saving is an estimate of 0.5 to 0.7 ms a target change), and the real cost (Dev/PerfTest.lua step targetparts, `/cine debug perf`, in game: same parts hidden old and new, at least 5% cheaper).
