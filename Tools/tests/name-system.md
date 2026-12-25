# Name system (Forever): test ledger
Goal: our names over heads sit where the game's would, over the head at any distance (a player, 2026-12-25: on the NPC's face, lower far off).
Code: Plates/PlateParts.lua (Look, DrawName's SetPoint), Plates/PlateGuild.lua (the title line), Core.lua plateNameCloseY / FarY
Test: Dev/NameProbeTest.lua, /cine debug nameprobe. Older facts: Tools/tests/name-scale.md

## Known, not tested again
- Our name's bottom is a fixed ~43 units under the game's plate name's (PlateParts, Fixed at zoom 4), tuned on nameplateSize 3, Thin; the game's default size is 1. The title goes under that.
- A plate is laid out from its bottom up (game source, NamePlateUnitFrameMixin:UpdateAnchors): bottom to name = cast area + gap + health bar + gap, so it changes with size and style.
- Your target's plate doesn't shrink by distance (forever.plate.selected-no-distance-scale).
- Plate places can't be read (restricted regions): placement is read off screenshots.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Spread over the whole range, does each plate's scale follow its camera distance, and is it linear? | forever | YES, linear to ~46 yd, then flat | run 1, forever.plate.scale-gives-camera-distance |
| Q2 | Is a 2% shrink (0.98) precise enough to give the distance? | forever | YES, within ~0.02 yd of the 0.5 one | run 1 |
| Q3 | Does the scale follow a gliding camera with no lag? | forever | It changes through the glide; lag not measured | run 1 glide line |
| Q4 | Which part of a plate stays put over the unit: top, middle or bottom? | forever | The BOTTOM, to the pixel | run 1, forever.plate.pinned-by-bottom |
| Q5 | Where do the game's names and titles sit against that point? | forever | On it at every zoom, title lowest, name over it | run 1 reference |
| Q6 | Does the candidate (title on the plate's bottom edge, name on it) clear the head? | forever | YES at zoom 3, 8, 15, where the game's stand | run 1 reference |
| Q7 | Does Slug text grow smoothly? | forever | NO, whole pixels like plain text | run 1 slug |
| Q8 | Does growing text look good to the user? | forever | NO, either way: "like watching a worm wriggle" | the user, 2026-12-25 |
| Q9 | Any name or plate setting new since the 2026-11-30 list? | forever | Listed in the log; nothing the design needs | run 1 settings |
| Q10 | Is the plate's scale readable in a fight? | forever | Not needed: no distance in the design | - |
| Q11 | Where does the built name stand at size 1, Block and size 5, with CineMode on? | forever | On the plate's bottom edge, clear of the head, the same pixel row at size 1, 3, 5 and Block; NPCs, your target, players with and without a guild; the game's own name of the same player (Elthas, zoom 5) on the same line | run 3 |
| Q13 | Titles alone and an icon in front, seen in game? | forever | open: no service NPC near in run 3 (offline only: nameplacematrix) | a run by a vendor |
| Q12 | Is retail's plate pinned by its bottom too? | retail | open | the build's run |

## Plan tree
- Taken: one size, the lowest line's bottom on the plate's bottom edge, the name over the title. No distance reading.
- Built 2026-12-25 (ns.PlacePlateName, ns.LiftPlateName; Forever only, retail and Classic Era as before). Players' own raises count as their difference from the defaults: no migration. Offline: nameplacematrix.lua.
- Then need: Q11. Q12 only if retail is to change too.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q9aa7) | 2026-12-25 | nameprobe | Q1-Q9 | Q11, Q12: nothing built yet. Its 2 FAILs were the test's (UI scale left out, first zoom still gliding), fixed |
| 2 (q0188) | 2026-12-25 | nameprobe | none, stopped | Q11. The test's fault: it left the friendly NPCs row as the player had it (off in cities) and waited with no end for names that could not come. Now it turns on every row itself (Tools/offline/nameproberows.lua) and no wait but the one click is open-ended |
| 3 (q0cea) | 2026-12-25 | nameprobe | Q11 (5 PASS, 21 NPC and 180 player names read, 0 wrong; 13 shots looked at) | Q13: the NPCs near were no service NPCs, so its titles alone and icons shots show plain names. 2 of 5 NPC plates had no name of ours: both behind the tree trunk (the sight fade, most likely; not logged) |
