# Frames: the rescan walks the children only when something moved (fix card)
Fix: Every 5 seconds the scan (ns.BuildManagedListStep) looked over every child of UIParent twice (top-level frames, addon frames) and the minimap's children and parts, and nearly every look found a frame it already held. In the player's setup that was 58% of the scan (35%, 23% and 21% with the minimap), one tick of up to 10 ms every 5 s.
Found by: the ownsync test, runs q49d8 and qe33b (the parts' own timing, 2026-12-23), after a player case (a Discord thread)
Code: Frames.lua: ns.ScanWalkDue, ScanTopLevelFrames, ScanAddonFrames, ns.FindMinimapHeader, ns.BuildManagedListStep
Clients: both
Base: 13062147

## Before / after
- Before: each round walked UIParent's children (about 570) for the damage meter and swing timer and for each loaded addon with a name pattern or match function, and the minimap's children and the coordinates look, every 5 s.
- After: a walk is made only when what it reads moved since its last one: the count of UIParent's children (or of the minimap's and its cluster's), the frames we hold (ns.managedVersion), and the rows that decide what it adds (the addons whose walks are on, the minimap's handled parts). Every twelfth round (a minute) walks whatever. The whole scan (ns.BuildManagedList: login, a page switched, the frames waking) always walks. ns.perfOld.scanGate restores the old way.

## Who relies on the old behavior
(`python -I Tools/audit.py refs BuildManagedListStep FindMinimapHeader ScanAddonFrames ScanTopLevelFrames SCAN_INTERVAL`, every hit read.)
- Players: nothing saved or migrated. A frame found by a walk is found as before when the children's count moves, which every new frame does.
- Other features: the rows on the Frames pages work as before. The full scan still runs at login, on a switch and when the frames pass wakes; the managed list's version still moves when a frame is added or let go, so a let-go frame is looked for again at the next round.
- Other addons: Support/ scanners (the scanners list) are untouched and still run every round.
- Tests that encode it: simgarbage, garbagecut, heldcheckbench, tickrestmatrix and the Dev/PerfTest weighs call BuildManagedListStep itself; they count garbage or time, not what is found.

## States (the matrix)
The kind of frame (a named addon frame, an unnamed one an addon's match picks, the damage meter by name, an addon's button on the minimap), what happened to it since the last rounds (nothing, made after, made while its row was off and the row switched on after, an unnamed frame that only later became what the match picks), and how many rounds ran after (1, or 12). Outcome: whether we hold the frame, and whether the first round after walked the children.
Test: Tools/offline/rescangatematrix.lua forever
Test: Tools/offline/rescangatematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| rescan-gate | change=none | found=yes walked=yes | found=yes walked=no |
| rescan-gate | kind=match change=filled rounds=1 | found=yes walked=yes | found=no walked=no |
| rescan-gate | kind=match change=filled rounds=12 | found=yes walked=yes | found=yes walked=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low-medium: everyone, rarely noticed. A frame that appears without a new child, or an unnamed one an addon's match picks only after it is filled in, is found by the minute's full look instead of the next round (up to 60 s, not 5 s). Those need a frame that exists before it looks like what the addon wants; named frames and every new frame move the child count and are found at the next round. Not proven offline: the real game's frames (a damage meter or swing timer opened late, Questie's pins on the minimap, an addon's minimap button made after login, the coordinates). The ownsync run (Tools/tests/ownsync.md) shows the walks skipped and the scan's ms. ns.perfOld.scanGate is the quick way back.
