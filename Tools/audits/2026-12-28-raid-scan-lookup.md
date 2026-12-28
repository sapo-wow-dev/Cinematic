# Raid and party scan: a part's entry looked up, not searched for (fix card)
Fix: SortRaidPart walked ns.managed for every raid and party frame part it already had, each scan round. More members made both the walks and the list longer. Now ns.managedOf[frame], kept by AddFrame and RemoveFrame.
Found by: /perf 2026-12-28 (forever-1798382461: scanner 2 0.518 ms and scanner 4 0.278 ms a round, solo)
Code: Frames.lua: AddFrame, RemoveFrame, SortRaidPart (HeldEntry)
Clients: both
Base: 64ed89e4

## Before / after
- Before: each part's entry found by a walk over every managed frame.
- After: the same entry, by one table read. Same frames, groups and order.

## Who relies on the old behavior
- Players: nothing saved; the same frames faded under the same rows.
- Other features: AddFrame and RemoveFrame are the only two places in the addon that change ns.managed.
- Tests: Dev/SupportLabTest.lua puts a stand-in entry in ns.managed itself; not a raid part, never sorted here.

## States (the matrix)
found, scanned again, a player's frame given a pet and back, the players let go and found again, a stepped round, a raid of 40: old way (ns.perfOld.raidWalk) and new, each in a fresh load.
Test: Tools/offline/raidscanlookup.lua forever
Test: Tools/offline/raidscanlookup.lua retail

## Meant to change
Nothing but the work: Lua steps a scan, old to new: 5 raid members 35,730 to 16,670; 10: 65,450 to 24,690; 25: 202,600 to 48,740; 40: 411,750 to 72,790 (5.7 times less).

| Matrix | Cell | Before | After |
|--------|------|--------|-------|

## Risk
low. Not proven: the ms in a real raid (no recording of one).
