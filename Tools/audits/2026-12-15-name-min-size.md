# Names: a Min size, no name drawn under it (fix card)
Fix: a player's names over heads were "really tiny" (default settings) until he targeted them; nothing limited how small a name could be drawn on screen (the plate the game scales down, a low Far size, a small row Size)
Found by: player case 2026-12-15 (a Discord report: "the text only shows up at a readable font after I select them"), the user: "there should be no scenario where text should ever be that small"
Code: Plates/PlateParts.lua: UpdateLook (the 0.5 floor after the Far names step, the on-screen floor by text.scaleRatio, the Min size's pixel floor), DrawName (text.minPx, text.rowMul), PlateNamePxPer (text.scaleRatio), PlateNameWhyLines; Plates/NameRowLook.lua: GAME.MinPx; Style/Studio/Frames/Names.lua and Options.lua: the Min size slider; UI/Why.lua: ExplainOwn
Clients: both (the pixel and plate floors apply to retail's names too; the 0.5 curve floor is Forever's)
Base: 8cb6c162

## Before / after
- Before: a name's size on screen was its size times its plate's scale times its row's Size. The game draws an untargeted plate smaller (your target's isn't shrunk), and our name sits on it and followed it down, so names could be a few pixels high, readable only once targeted. The curve's size had a 0.2 floor; the Far names step went under it.
- After: no name goes under (1) half its size on screen (the plate's shrink made up for), and (2) the new Min size's pixels of letter height (Names page, Name tab, Text: the game's value 8; every row can set its own, rows inherit from Default as Size and Opacity do). The size grows to hold it, so the name keeps one size on screen. /cine why on a name says which held it.

## Who relies on the old behavior
(`python -I Tools/audit.py refs UpdateLook plateNameMinPx NAME_LOOK_GAME`, every hit read.)
- Players: every player whose names would be drawn under 8 px (a small plate scale, Far size or row Size, a low UI scale and resolution) sees them raised to 8 px. Names at ordinary sizes (about 10 px and up at 1080p) are untouched. The user decided 2026-12-15: "Give everyone 8 px" (existing players too, no migration). Saved settings are not rewritten: plateNameMinPx / nameLook<row>MinPx are new keys that start "inherit" and give 8 (NameRowLook's GAME), like every other name setting.
- Other features: PlateGuild's second line reads GAME by setting name (MinPx isn't one of its Line2 settings: no effect); Options' tab lists and "Own:" heading read the key lists (MinPx added to the Name tab and shown as "N px"); name themes (NameThemes.lua) carry no MinPx.
- Other addons: none (Support/ has no hit).
- Tests that encode it: Tools/offline/namescale.lua's "size within 10% of the game's" (8 to 25 yards now), "0.8 of near at zoom 2, 6, 10", the UI-scale check (8 yards) and the walking test (UI scale 0.64): already changed and OK'd in 8cb6c162 (the 0.5 floor). Engine rule all.fontstring.scale-steps-by-font-size (whole-pixel steps) unchanged.

## States (the matrix)
The letter pixels a unit of size gives (6, 10, 16.8), the plate drawn at the UI's scale or small (0.3), the Min size (default, off, 14); both clients.
Test: Tools/offline/nameminpxmatrix.lua forever
Test: Tools/offline/nameminpxmatrix.lua retail

## Meant to change
Only these cells may change. (Before: the old code, no floor on screen; the 0.5 floor on the curve was in 8cb6c162 and doesn't show here.)
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| name-min-size | client=forever px=6 plate=ui min=default | 6 px | 8 px |
| name-min-size | client=forever px=6 plate=ui min=14 | 6 px | 14 px |
| name-min-size | client=forever px=6 plate=small min=default | 6 px | 10 px |
| name-min-size | client=forever px=6 plate=small min=off | 6 px | 10 px |
| name-min-size | client=forever px=6 plate=small min=14 | 6 px | 14 px |
| name-min-size | client=forever px=10 plate=ui min=14 | 10 px | 14 px |
| name-min-size | client=forever px=10 plate=small | 10 px | 17 px |
| name-min-size | client=forever px=16.8 plate=small | 16 px | 28 px |
| name-min-size-retail | client=retail px=6 plate=ui min=default | 6 px | 8 px |
| name-min-size-retail | client=retail px=6 plate=ui min=14 | 6 px | 14 px |
| name-min-size-retail | client=retail px=6 plate=small min=default | 6 px | 10 px |
| name-min-size-retail | client=retail px=6 plate=small min=off | 6 px | 10 px |
| name-min-size-retail | client=retail px=6 plate=small min=14 | 6 px | 14 px |
| name-min-size-retail | client=retail px=10 plate=ui min=14 | 10 px | 14 px |
| name-min-size-retail | client=retail px=10 plate=small | 10 px | 17 px |
| name-min-size-retail | client=retail px=16.8 plate=small | 17 px | 28 px |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low to medium: names that were under 8 px on screen get bigger, at any default; nothing bigger changes. A plate the game draws at 0.3 of the UI's scale (rare: plates not held one size, CineMode off or another addon's CVars) now shows its names at half size or more instead of 0.3. Not proven offline: the real plate scales and the measure of pxPer in game (a plate scaling in from nothing gives no measure, so no pixel floor then; the 0.5 curve floor holds), and the default 8 against ordinary names at 1080p (about 10 px: in game, /cine why on a name shows its pixels).
