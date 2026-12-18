# Frames scan: the top-level walk fills a kept list instead of a new table (fix card)
Fix: ScanTopLevelFrames made a new ~570-slot table of UIParent's children ({ UIParent:GetChildren() }) every scan round while the Damage meter or Swing timer page is on: 8.2 KB and 0.87 ms a round in /cine debug perf partsplit q18bb (Forever, 2026-12-18). Now a kept list filled each call (ns.FillChildren, ns.scanKidsTop), as ScanAddonFrames' (cfbce2d2: its part fell 37.6 -> 0 KB in q18bb).
Found by: /perf 2026-12-18 (BuildManagedListStep 11.2 KB/s; the two partsplit runs)
Code: Frames.lua: ScanTopLevelFrames (ns.scanKidsTop)
Clients: both
Base: f1bfc8bd

## Before / after
- Before: with the Damage meter or Swing timer page on, each scan round (5 s) made a table of every top-level frame.
- After: the same walk over the same frames in the same order, into one kept list. Nothing found differently: each frame lands in the group it did.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ScanTopLevelFrames`, and the offline tests naming DamageMeter, SwingTimer or extraFrames.)
- Players: nothing saved; the same frames faded under the same rows.
- Other features: AutoPatternGroup (a name a supported addon's row claims is left to the row), IsWindow (an added window is never faded), the added-frame held look (B79, 02ad929c) below the walk: untouched.
- Other addons: none; the walk's per-frame work is unchanged.
- Tests that encode it: heldcheckbench (the held look, a round's game calls and garbage), garbagecut, damagedemonometer, framepicksecret, followhudsteps, layoutswingkit; none read the walk's list. ScanAddonFrames' card 2026-12-18-scan-kids-list.md is the same change.

## States (the matrix)
kind of top-level frame (named DamageMeter..., SwingTimer..., one a supported addon's row claims, an added frame, an added window, an unnamed one) x the pages on or off (off: no walk at all). Outcome: the group the frame ends in, and how many times UIParent's children were asked for. Plus a garbage check, the new way against the old (ns.perfOld.scanKids).
Test: Tools/offline/scantopmatrix.lua forever
Test: Tools/offline/scantopmatrix.lua retail

## Meant to change
Nothing in the matrix: every cell is as the old code gave it, the walks included (one with the pages on, none off). Only the garbage changes (the check below the matrix: ~9.9 KB -> 0.3 KB a scan).
| Matrix | Cell | Before | After |
|--------|------|--------|-------|

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none yet | (audit.py oldtests decides) | | | |

## Risk
low: a frame the scan itself makes while it runs would be found next round (nothing known does); the kept list holds frame references between scans (frames are never freed in the game). Not proven offline: the game's real garbage and ms: /cine debug perf partsplit's "top level frames" part (8.2 KB, 0.87 ms before).
