# Names: the pixel measure taken after the counter set the scale (fix card)
Fix: a name over a head was measured (pxPer) at a scale it did not draw at, 1.56x too big at UI scale 0.64, so Min size, Max size, the on-screen floor and the whole-pixel hold all read a height that was not the drawn one (Forever)
Found by: the user's in-game run q3b87 (Dev/NameReshowTest.lua, 2026-12-15): `px 32.000 pxPer 32.812 ratio 1.563` while `drawn 16.384 es 0.640`, `text scale 0.640 ignoring true`
Code: Plates/PlateParts.lua: DrawName (ns.plateNameCounter.Apply now before ns.PlateNamePxPer, no longer at the end)
Clients: forever (retail has no counter: its Fixed size scale is set after the measure, as before)
Base: HEAD

## Before / after
- Before: DrawName measured the text's pixels per unit of size (ns.PlateNamePxPer) from its effective scale, then at the end of the draw the counter set that scale (ignore the plate's, the UI's 0.64). A text first drawn, or still at scale 1 after a hide, on a plate not yet scaled down read 1.0: pxPer, text.px (held whole pixels) and text.scaleRatio came out 1.56x. The name still drew at the right size, but a name really drawn at 6 px read about 9-10 px, so Min size 8 did not raise it, Max size clamped too early and the on-screen floor was off. State-dependent: texts already settled (scale 0.64) measured right.
- After: the counter runs first, so the measure sees the scale the text draws at. Every state measures 1.00 of what it draws.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PlateNamePxPer plateNameCounter`, read.)
- Players: names whose first measure used to come out 1.56x big (a text first drawn, or shown again, on a plate not at the UI's scale yet). Their Min size floor (default 8 px) now acts on the real height: a name drawn under 8 px is raised to 8, as the setting says; before it was left under 8 in these states. Names drawn at 10 px and up are untouched. Max size (new, Off) clamps at the real height. No saved setting changes.
- Other features: PlateGuild's title line is scaled by the same Apply (unchanged); DressName now reads the text's scale after the counter set it (it drew its glow and band at the old scale for that first draw: now the right one); /cine why reads pxPer, now the real one.
- Other addons: none.
- Tests that encode it: Tools/offline/namescale.lua (Apply itself, unchanged), nameminpxmatrix.lua (injects pxPer, unchanged).

## States (the matrix)
The text's state as it comes to the draw: fresh (not ignoring, scale 1, plate at 1.0), ignoring with scale 1 (hidden and shown again), settled (ignoring, 0.64), a plate the game made smaller (no counter). Retail: fresh and small.
Test: Tools/offline/namemeasurematrix.lua forever
Test: Tools/offline/namemeasurematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| name-measure | client=forever state=fresh | pxPer 1.56 of drawn | pxPer 1.00 of drawn |
| name-measure | client=forever state=ignoring1 | pxPer 1.56 of drawn | pxPer 1.00 of drawn |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Forever only; a name first drawn or shown again that was left under its Min size now reaches it (a few px bigger, once, at the first draw); nothing else moves. Pinned offline through the real OwnName > DrawName with a model of the game's scale rules; the real engine's scales in the first frames are in game only (Dev/NameReshowTest.lua logs them).
