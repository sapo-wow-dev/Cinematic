# Cursor Hide: its driver runs only when it has work (fix card)
Fix: Cursor Hide's driver (an every-frame OnUpdate) ran whenever its page was on, out of CineMode and where its Show in row was off too, reading the row 4 times a second only to see it come on
Found by: user question 2026-12-03 ("why would we ever check when the show in row is not true?")
Code: UI/CursorHide.lua: Apply, DriverWanted, RowOnHere; Core.lua: ns.WatchRow, ns.CheckRowWatchers (called in the tick's second half)
Clients: both
Base: cb0c3692

## Before / after
- Before: with the page on, an OnUpdate ran every frame all session; out of CineMode or with the row off it only read the row (every 0.25 s) and returned.
- After: it runs only with Replace cursor icon on (which works everywhere, as before), or in CineMode with its Show in row on, or for the Hide Cursor key's own run. The tick's second half asks a watcher (ns.WatchRow) that starts and stops it as that changes. What the player sees is meant to be the same; the cursor can go up to the second half's pace later after the row comes on (0.1 s moving, about 0.25 s in CineMode at rest through ns.FramesWatch, up to 1 s when no frame row can fade anything).

## Who relies on the old behavior
- Players: none for the look; a row coming on is noticed a little later at rest (above).
- Other features: the page switch (PageSwitch passes its value: now given ns.ApplyCursorHide, which drops it), the Replace tick and the row's apply (now Apply at once), PLAYER_LOGIN, the Hide Cursor key (its run kept whatever the row says), /cine reset (stops it, as before), /cine debug cursor (now says driver running/stopped and why).
- Other addons: none.
- Tests that encode it: Dev/CursorReplaceTest.lua calls ns.ApplyCursorHide (no argument: unchanged).

## States (the matrix)
Page on/off, Replace on/off, CineMode on/off, row on/off, and how it's reached (the page's apply, the watcher alone, the switch's apply with its value, the key).
Test: Tools/offline/cursorhidedrivermatrix.lua forever
Test: Tools/offline/cursorhidedrivermatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cursorhide-driver | page=off path=watch | driver=on | driver=off |
| cursorhide-driver | page=on replace=off cine=off path=apply | driver=on | driver=off |
| cursorhide-driver | page=on replace=off cine=on row=off path=apply | driver=on | driver=off |
| cursorhide-driver | page=on replace=off cine=off path=watch | driver=on | driver=off |
| cursorhide-driver | page=on replace=off cine=on row=off path=watch | driver=on | driver=off |
| cursorhide-driver | page=on replace=off cine=off path=switch | driver=on | driver=off |
| cursorhide-driver | page=on replace=off cine=on row=off path=switch | driver=on | driver=off |
| cursorhide-driver | page=on replace=off cine=off path=key | driver=on after-key=on | driver=on after-key=off |
| cursorhide-driver | page=on replace=off cine=on row=off path=key | driver=on after-key=on | driver=on after-key=off |

(page=off path=watch: the old code has no watcher, so its driver stayed as the cell's opposite state left it; not a player state.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the hiding itself is unchanged (Update and Blocked as before, Blocked still reads the row while it runs). In game only: the delay before the driver starts after a camera mode starts at rest; the stand-in has no real tick pace.
