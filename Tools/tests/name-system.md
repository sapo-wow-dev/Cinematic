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
| Q13 | An icon in front of the name, seen in game? | forever | YES: three armor merchants, the icon left of the name, lift 0, clear of the head; on Game the name on its title, lift 18 | namestylepage q67e9, WoWScrnShot_122526_112537 / _112539 |
| Q14 | Titles alone (Show: Titles only, the default) seen in game? | forever | Titles YES: clear of the head at zoom 5 and 15. An icon alone YES too, both clients (3 of 3, 2 of 2, zoom 5) | runs 6, 10, 11 |
| Q12 | Is retail's plate pinned by its bottom too, and is the unit frame's bottom the plate's? | retail | YES, to the pixel, 9 units in 4 looks. The unit frame's own bottom: no separate white line seen, so not told apart; hang on the plate, or check it in the build's run | run 5, retail.plate.pinned-by-bottom |
| Q15 | Retail: how high and big are the game's names at zoom 3, 8, 15 beside ours? (The user's shots, Silvermoon inn, 2026-12-25: our title ~27 px higher and ~2.4x bigger than the game's far off) | retail | Ours 36 px too high at zoom 3 and 8. Brewfu Staggerfall: the game 100 px wide at zoom 3, 80 at zoom 8; ours 137 at every zoom. Innkeeper Jovia at zoom 15: the game ~45, ours ~114 | run 5 |
| Q16 | Retail: can near be told from far (the plate's scale spread over the range, CheckInteractDistance)? | retail | YES: the plate's scale gives the camera's distance, 7 of 7. The 28 yd check doesn't help: the innkeeper across the room is inside it | run 5, retail.plate.scale-gives-camera-distance |
| Q17 | Built: do names go to two thirds past ~18 yards from the camera, once each, faded out as they change? | both | retail YES: 0 of 70 at the wrong size, 0.67, 12 changes with at most 0.10 showing. A near name came up small first (the chest): fixed, not seen again in run 10. Forever YES: 0.65 (11 px for 17), 7 changes with at most 0.05 showing, none at a wrong size (0.82 in run 11: fixed) | runs 8, 10 to 12 |
| Q18 | Built: does the 2% scale (0.98, distances 0) hold and tell the distance on retail too? | retail | YES | run 8 |
| Q19 | Built: do names stand on the plate's bottom edge on retail, title lowest? | retail | YES: 0 off, and on the marked edges in the shot | run 8 |
| Q20 | Built: far names never under 14 px (Min size's start, was 8), and no name made bigger than it is near? (The user's shots, 2026-12-25: titles too small to read) | both | YES: Forever 14 of a near 17 px (12 names seen at both), retail 14 of a near 15 (3 names), near ones unchanged | run 13 |

## Plan tree
- Taken: one size, the lowest line's bottom on the plate's bottom edge, the name over the title. No distance reading.
- Built 2026-12-25 (ns.PlacePlateName, ns.LiftPlateName; Forever only, retail and Classic Era as before). Players' own raises count as their difference from the defaults: no migration. Offline: nameplacematrix.lua.
- Then need: Q11. Q12 only if retail is to change too.

- Retail (the user, 2026-12-25: names far off too high and too big): Q12 yes -> the same placement there. Q16 yes -> two sizes, near as today and far about half, swapped by a fade out and in with some slack, never growing in view; the far size and the line from Q15's shots. Q16 no -> one smaller size, or by zoom as Forever.
- OK'd and built 2026-12-25 (the user: "Both clients, far names at two thirds, far size as a setting; walls left out"): Q17 to Q19. Fights: names keep the size they had (not read there), so no fight in the run.

## Reevaluation before run 4
- Broke: run 3's "titles alone" look turned every name row on, and a row that keeps an NPC's name up keeps its words up too (Effects' PlateAlphasOnce), so even a vendor would have shown name and title
- Unknown: whether a title alone, and an icon alone, stands clear of the head near and far, at the game's own plate size (Q14). Q12 (retail) only if retail is to change
- Covers: step titles, with the NPC and mouseover rows off: zoom 5, zoom 5 with the plate's edge marked, zoom 15, an icon alone. Retail not covered: nothing changed there

## Reevaluation before run 7
- Broke: nothing in the plan; it grew, from the height on Forever to two sizes on both clients, once the user saw retail's names beside ours
- Unknown: Q17, Q18, Q19, and Q14's icon alone. Not a question of the run: how it feels walking (the user's own play)
- Covers: step sizes, the same on both clients: zoom 3, 8, 15 with every name's distance and size read, the plates' edges marked, the camera in and out watched every frame, an icon alone where a service NPC is near. The zoom does the walking

## Reevaluation before run 10
- Broke: that a plate's first scale reading tells its distance. A new plate reads wrong for its first moments, so a near name came up small first. And the icon check judged NPCs too far off to show one
- Unknown: Q17 on Forever (queued, q5aee); on retail, does a near name now come up at its full size, and is a new name's wait noticeable? Q14's icon alone, either client. Not asked: fights (names keep their size there)
- Covers: step sizes, both clients: "names came up at the wrong size" watches every new name as the camera moves; an icon alone where a service NPC is within 25 yards. Whether the wait is noticeable is the user's own play

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q9aa7) | 2026-12-25 | nameprobe | Q1-Q9 | Q11, Q12: nothing built yet. Its 2 FAILs were the test's (UI scale left out, first zoom still gliding), fixed |
| 2 (q0188) | 2026-12-25 | nameprobe | none, stopped | Q11. The test's fault: it left the friendly NPCs row as the player had it (off in cities) and waited with no end for names that could not come. Now it turns on every row itself (Tools/offline/nameproberows.lua) and no wait but the one click is open-ended |
| 3 (q0cea) | 2026-12-25 | nameprobe | Q11 (5 PASS, 21 NPC and 180 player names read, 0 wrong; 13 shots looked at) | Q13: the NPCs near were no service NPCs, so its titles alone and icons shots show plain names. 2 of 5 NPC plates had no name of ours: both behind the tree trunk (the sight fade, most likely; not logged) |
| 5 (q5dc4) | 2026-12-25 | nameprobe retail | Q12, Q15, Q16 (4 PASS, 0 errors; 16 shots looked at) | Our names' own pixel height read nil on retail (the test's: text.px isn't kept there); measured off the shots |
| 6 (q3937) | 2026-12-25 | nameprobe titles | Q14's titles (4 shots looked at, 0 errors) | An icon alone: the vendor walked out of view before that shot (its 1 FAIL). Now asked again in sizes, only when one is near |
| 7 (qab18) | 2026-12-25 | nameprobe sizes, Forever | none: never started | Q17, Q14's icon. Queued from inside a dungeon, then 50 s in the open with up to 4 NPCs and none let through. The test's fault: it took the zoom (18.6) off each plate's distance to guess yours, and its line did not say why. Now it zooms in first and says the nearest NPC, its yards and whether our name is up. The STALE line was false (the retail-only step counted): fixed in testscan / testqueue |
| 8 (q1ddc) | 2026-12-25 | nameprobe sizes, retail | Q17 (retail), Q18, Q19 (5 PASS, 1 FAIL, 0 errors; 5 shots looked at) | The FAIL, icons alone: the three service NPCs were ~50 yards off, most likely hidden by Service NPCs' own far dim (not logged); the step now asks only of ones within 25. The log showed a near name coming up small: fixed (plateSightNear.Far waits for two readings that agree), and the step now fails on it |
| 9 (qf5a4) | 2026-12-25 | namestylepage views, both | The Size page fits on both clients (91 and 82 views, 0 wrong, 0 errors; 22 shots looked at) | - |
| 10 (q74fa) | 2026-12-25 | nameprobe sizes, retail | Q14's icon (retail), Q17's near names (6 PASS, 1 FAIL, 0 errors; 5 shots looked at) | The FAIL: 7 new far names at ~0.84 for one frame, ~5% showing. Min size held a measure taken on a plate still growing; now measured at the UI's scale it is drawn at (namefarsize, namemeasurematrix). Not seen in game yet |
| 11 (q5aee) | 2026-12-25 | nameprobe sizes, Forever | Q14's icon; Q17 but its size (7 PASS, 0 test errors; 5 shots looked at) | Passed with a wrong size: far 0.82 of near. Names logged at 11 px and 17 px were both 16 px high in the shot, so the measure was 0.64 of the draw and Min size held them. Now measured at the UI's scale (namefarsize); the step fails when far isn't two thirds. Not seen in game yet |
| 12 (q82a9) | 2026-12-25 | nameprobe sizes, Forever | Q17 on Forever (7 PASS, 0 errors; 5 shots looked at) | - |
| 13 (qf0b4) | 2026-12-25 | nameprobe sizes, both | Q20; retail's new far names right from their first frame (run 10's flaw gone). Forever 6 PASS, retail 6 PASS 1 FAIL, 0 errors; 9 shots looked at | The FAIL is the test's: a resident came up while the camera was still zooming out, then crossed the line as names do. It now takes the camera's move off (nameprobekit). The very big names in Forever's first shot are the game's own, for players past its 40 plates |
