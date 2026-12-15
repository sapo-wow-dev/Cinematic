# Leatrix Plus support: test ledger
Goal: Leatrix Plus's own XP bar fades like the game's, and the minimap buttons it makes for other addons hide cleanly (a player's comment, 2026-12-13, client not said).
Code: Support/LeatrixPlus.lua, Frames.lua (IsAddonMapButton, TameIconFade, ns.FindMinimapHeader); Dev/LeatrixPlusSupportTest.lua (the ready recipe and `/cine debug leatrix`); offline: Tools/offline/leatrixkit.lua (the test itself). Forever: not installed on retail.
Notes on the addon: Tools/addon-kit/addons/Leatrix_Plus.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does anything of ours fade its XP bar? | forever | run 1: NO. Run 2 (q52b5, q55a6): YES, hides with the Experience and Reputation rows, back at 1.00, down in CineMode. Its hover not tested | run 1 step 3; q52b5 + q55a6 step xp, shots 091205, 091209, 091218 |
| Q2 | Do the game's own bars stay at 0 under it through our fades? | forever | YES, 0.00 hidden and shown | run 1 step 3 |
| Q3 | Is each copied minimap button on the Addon buttons row, hidden by it, and kept hidden as Leatrix Plus sets its alpha? | forever | YES, all three copies and both originals, 0.00 | run 1 step 5, shot 062511 |
| Q4 | Does a button outlast the map going into CineMode, its Hide addon buttons off? | forever | open: the player's own Minimap row keeps the map up in CineMode, so the PASS says nothing | next run: hide the Minimap row by its key first |
| Q5 | The same over a real pass of the mouse, with it on? | forever | buttons come up and go at once; the map stayed up, so beside a hiding map it's open | run 1 step 6; next run as Q4 |
| Q6 | Does our fade fight its button bag's own fade (an animation since 1.60.31)? Are the buttons in it gone once it closes? | forever | no flicker, all gone after it closes. But the buttons stand at 1.00 from its first frame while the bag is at 0.02: they ignore its fade in (seen in the numbers, not in a shot). Its fade is too gradual for the test's turn count to be sure | run 1 step 8 |
| Q7 | Is its header found in the Glass theme, which has no background in its backdrop? | forever | NO: not faded, an empty strip stays over the map in CineMode | run 1 step 8, shots 062558, 062618 |
| Q8 | With its square map, does the blue quest outline hide when the map is faded full size (a fight, the cursor sweep)? | forever | NO offline, FIXED in main by 92d72260 (v2.1.56: our blank mask set as the map hides, theirs once shown). Not seen in game with it on; run 2 has two shots of it (map blank, square map back) | Tools/offline/leatrixmask.lua; UI/NodeSweep.lua; Leatrix_Plus.lua:19828 |
| Q9 | With its Show header on hover, do the zone name, tracking, calendar, clock and header bar stay hidden after CineMode, mouse away? | forever | YES (q52b5): all five at 0.00 after CineMode, 1.00 with the mouse, gone after | q52b5 steps header, hover, shot 091312 |
| Q10 | Its player chain and class colors beside our Unit Frames look? | forever | Looks fine in one shot (cat form: chain round the portrait, nothing overlaps); class colors not judged | q55a6 shot 094303 |

## Plan tree
- Q1 no: find the bar by its rows' parts, fade it as the Experience bar does. Q2 no: hold the game's bars at Leatrix Plus's 0.
- Q3 no: the log says who fades the button and its parent. Q4 or Q5 no: the watch lines say when it's over the map and whether its own fade was running.
- Q6 flicker: follow the bag's own alpha, hooked. Buttons left up: the log says on what parent.
- Q7 no: tell the header by its edge and height, not its background.
- Everything passes in Q3-Q6: not reproduced here; ask the player for /cine log and what they see.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q0d82) | 2026-12-13 | leatrix | Q1-Q3, Q6, Q7 | Q4, Q5: the test didn't hide the Minimap row, so the map never went. It must, and the verdict must SKIP when the map stayed up |
| 2 (q52b5) | 2026-12-15 | leatrix | Q1, Q4-Q9 with the fixes in: 63 pass, 1 FAIL that was the test (XP 'comes back' read mid-fade) | Q10: the Unit Frames look was off, the shot used behind= |
| 2b (q55a6) | 2026-12-15 | leatrix solo setup xp header back | the FAIL fixed (1.00), Q10 shot with our look on: 20 pass | |
| 3 (q542f) | 2026-12-15 | addonkit Leatrix_Plus | solo and probes 'none' ran; Leatrix_Plus's own probes did NOT: its step reloaded for its options ("Leatrix Plus starts with the options this test needs") and the run picked up at step 6, so step 5's kit.Run never ran. No frame list yet. Unknown whether other addons with a ready recipe hit the same | |
| 4 (q17ae) | 2026-12-15 | addonkit Leatrix_Plus | Its probes ran now (kit fix). 14 differences vs the run's own baseline, all declared since (ns.AddonKitExpect, Support/LeatrixPlus.lua): hooks on SetCVar, StaticPopup_Show, Minimap.SetMaskTexture, PlayerFrame_ToPlayerArt/ToVehicleArt replaced; AddonCompartmentFrame and the compass hidden; clock, calendar and the game's bars at 0. Rows: the flight bar row's test called its XP bar (bar + fill) NOT COVERED: the addon test didn't know StatusBars follows those rows. Fixed in Dev/AddonTest.lua Coverage | run 5 |
| 5 (q9359) | 2026-12-15 | addonkit Leatrix_Plus | PASS: 15 pass, 0 fail; rows 8 pass, 0 fail, 3 can't tell (header and buttons are at 0 by Leatrix's own options, the flight bar isn't made till a flight). diff.py all: 15 differ as declared, 0 FAIL. No Leatrix frame lacks a row; the flight bar's own frames were never on screen, so untested | |


## Built 2026-12-13, offline only (branch addon/leatrixplus)
Q1 rows follow the slots (StatusBars.lua), Q6 bag buttons let go as it opens, Q7 header by the tracking button's anchor, Q8 fixed separately in main (92d72260; this branch's NodeSweep change is not used), Q9 header parts' own alpha followed. Offline: leatrixheader, xprepbars 2e, and leatrixkit (the whole test rehearsed: 52 pass; with the bag fix taken out it fails).
Not known till the run: Q10, and how the map looks with its square mask while hidden (two shots in step header: map blank, square map back).

## Reevaluation before run 4
Broke: q542f (addonkit Leatrix_Plus): the probes step asked Leatrix Plus's setup Reload inside itself, the run picked up at the next step, and its probes never ran (Dev/AddonKitTest.lua). Fixed 2026-12-15: the step marks its probes to run again in that next step, once; Tools/offline/addonkittest.lua case 8 pins it (fails with the mark taken out).
Unknown: which frames Leatrix_Plus draws that we have no row for (the kit's probes and rows of it never ran); whether other addons with a setup Reload hit the same.
Covers: queue addonkit Leatrix_Plus once more; diff.py check Leatrix_Plus forever, and the rows log, name every frame missed.
