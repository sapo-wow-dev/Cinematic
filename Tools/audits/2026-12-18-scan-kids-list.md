# Frames scan: the addon rows share one kept list of UIParent's children (fix card)
Fix: ScanAddonFrames asked UIParent for its children afresh, a new ~570-slot table, for EVERY addon row with a pattern or a match function: four rows, 37.6 KB of the scan round's 57 KB (qbb6f). Now one kept list is filled once a call and each row walks it in its own order.
Found by: /perf 2026-12-18 (forever, run 15:36: BuildManagedListStep 11.2 KB/s, +8.6 since 2026-12-07; /cine debug perf partsplit qbb6f weighed the parts)
Code: Frames.lua: ScanAddonFrames (ns.scanKidsAddon, ns.FillChildren)
Clients: both
Base: 86e462af

## Before / after
- Before: each addon row with a pattern or a match function (Leatrix's flight bar, EllesmereUI's bars, Details, BigWigs...) made its own table of every top-level frame each 5 s scan round.
- After: the first such row fills one kept list; the rows after it walk the same list. A frame is claimed by the same row as before (the rows' order, names first, decides); no row finds anything it didn't, and none loses anything.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ScanAddonFrames ADDON_FRAMES BuildManagedList BuildManagedListStep`, 26 offline hits, 10 Dev, 38 Support rows read by their fields only.)
- Players: nothing saved. The same frames faded under the same rows.
- Other features: ns.ADDON_FRAMES rows are read by their fields (key, loaded, names, patterns, match) in AddonSupport.lua, Conflicts.lua, FrameGuess.lua: not changed. A row's match function is called per child as before, in the same order.
- Other addons: the Support/ rows' match functions run on the same frames in the same order; each can still be called more than once for a frame (a frame another row claims first is skipped by seen[], as before).
- Tests that encode it: heldcheckbench, garbagecut (BuildManagedListStep rounds), simgarbage (BuildManagedListStep's garbage ceiling), eqolchat/flarehover/glassextra/raidaurasmatrix (wrap or read AddScanner), leatrixheader/leatrixkit, healkit*, dlsupport, daylightuitimers; the ledger's "Ruled out: kept child/region lists in the frames list scan" (2026-12-03, 20.4 -> 22.9 KB, reverted) cached the child lists of a frame's own children, not this fetch: none of its reasons apply (no list is read stale: it is filled every call, and a frame made during the call is found next round as before).

## States (the matrix)
rows with a pattern or match (one, or three), the overlap between them (none; two rows wanting the same frames; a row listing by name a frame an earlier row's pattern matches; a row listing by name a frame a later row's pattern matches; a match function on unnamed frames), the first row's switch on or off. Outcome: the group each probe frame ends in, and how many times UIParent's children were asked for in one whole scan. Plus a garbage check on four rows, the new way against the old (ns.perfOld.scanKids).
Test: Tools/offline/scanlistmatrix.lua forever
Test: Tools/offline/scanlistmatrix.lua retail

## Meant to change
Only the walks count: the groups stay as they were in every cell.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| scan-list | rows=three overlap=none first=on | _a=slA _b=slB _c=slC walks=3 | _a=slA _b=slB _c=slC walks=1 |
| scan-list | rows=three overlap=none first=off | _a=- _b=slB _c=slC walks=2 | _a=- _b=slB _c=slC walks=1 |
| scan-list | rows=three overlap=same first=on | _a=slA _b=slA walks=3 | _a=slA _b=slA walks=1 |
| scan-list | rows=three overlap=same first=off | _a=slB _b=slB walks=2 | _a=slB _b=slB walks=1 |
| scan-list | rows=three overlap=nameAfter first=on | _a=slA _b=slB walks=3 | _a=slA _b=slB walks=1 |
| scan-list | rows=three overlap=nameAfter first=off | _a=slB _b=slB walks=2 | _a=slB _b=slB walks=1 |
| scan-list | rows=three overlap=nameBefore first=on | _a=slA _b=slA walks=3 | _a=slA _b=slA walks=1 |
| scan-list | rows=three overlap=nameBefore first=off | _a=slB _b=- walks=2 | _a=slB _b=- walks=1 |
| scan-list | rows=three overlap=matchFn first=on | _u=slA _v=slC walks=3 | _u=slA _v=slC walks=1 |
| scan-list | rows=three overlap=matchFn first=off | _u=slC _v=slC walks=2 | _u=slC _v=slC walks=1 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none yet | (audit.py oldtests decides) | | | |

## Risk
low: the claims are pinned in all 20 cells, both clients, as the old code gave them. A frame made by the scan itself while it runs (AddFrame creating a UIParent child) would be found by the next row before and only next round now: nothing in AddFrame or its hooks makes one that is known. The list holds frame references between scans (frames are never freed in the game). Not proven offline: the real garbage (the stand-in's own GetChildren makes a table the game's doesn't): /cine debug perf partsplit's "addon frames" part should fall from 37.6 KB to ~0, and the scan step's ms must not rise (ns.FillChildren copies one value at a time with select: ~570 values, a quadratic copy to measure).
