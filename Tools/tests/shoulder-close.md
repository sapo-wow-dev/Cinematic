# Shoulder Cam up close: test ledger
Goal: zoomed in, you stay over the shoulder instead of going to the middle (a player, 2026-12-10).
Code: Camera/ShoulderCam.lua (SpotYards, SPOT_EASE_FROM/TO, ns.ShoulderTestEase), Dev/ShoulderCamTest.lua (shoulderclose), Tools/offline/shoulderclose.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the current ease put you near the middle when zoomed in? | offline | YES on paper: share 0.146 at 3 yd, 0.053 at 2, 0 at 1 (spot 0.2) | Tools/offline/shoulderclose.lua |
| Q2 | Same on screen? | forever | open | shoulderclose run 1 step 1 |
| Q3 | With the ease at 0-1 yard, does the spot hold on screen at 2 and 1.5 yards? | forever | open | run 1 step 1 |
| Q4 | Does it jump, clip or look wrong zooming to 0.5 yards and back? | forever | open | run 1 step 2 + shots at 2 and 1 yards |
| Q5 | Does anything pause it at those zooms (Show in, etc.)? | forever | open | run 1 step 1, the paused column |

## Plan tree
Q3 yes and Q4 no jumps -> SPOT_EASE becomes 0-1 (or a slider), the confirm run is shoulderclose again with it as is.
Q3 yes, Q4 jumps near 1 yard -> try 0.5-1.5 in the same test (another pass), shots decide.
Q2 no (centered already at 4+ yards) -> something else centers you: the paused column and /cine log.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-10 | q59ff shoulderclose (forever) | Q2 in part: as is at 3 yd x -0.166, 2.5 yd -0.114, against ~-0.21 at 5 yd in the sweep's fresh frames (~79%, 54%: offline said 73%, 50%). Q5: never paused. Offset 0 = x 0.000 from 8 to 2.5 yd. | Q3, Q4: the bubble doesn't follow you at 2 yd and in, and after first person (the 0.5 yd stop and the sweep reached zoom 0) it sat in the wrong place until said again (rule forever.chatbubble.close-zoom-unreadable). 5 Say-again clicks: a pass outlasted the ~13 s bubble. The test's fault: rebuilt to read 5-2.5 yd only, both eases back to back per stop, shots for 2.5-1.5, sweep to 1.5 yd. |
| 2 | 2026-12-10 | q4b28 shoulderclose (forever) | Q2 YES: as is 1.00/1.02/0.96/0.78/0.54 of the 5 yd spot at 5/4/3.5/3/2.5 yd; shots: centered at 2 and 1.5 yd. Q3 YES: closer 1.00-1.07 at every stop; shots: over the shoulder at 2.5, 2 and 1.5 yd, model whole, no clipping. Q4 NO jump: biggest frame 0.002 (as is 0.008). Q5: never paused. 4 PASS, 0 errors. | Nothing. The test's fault fixed: the shots now have their own hands-off box (the stale "bubble ran out" box made you click Say it twice). Next: the change itself, then this test once more as the confirm run. |
| 3 | 2026-12-10 | q20d7 shoulderclose (forever, level 37 druid, Redridge) | The fix confirmed where read: now 1.00/1.02/1.02/1.03 at 5/4/3.5/3 yd, old 0.95/0.77 at 3.5/3 yd; no jump (0.008 a frame both); never paused. Shots: your model faded nearly out of sight at 2.5-1.5 yd on this character, the faint outline left of the middle. | The one FAIL was the test's: at 2.5 yd the bubble left the druid's head (y 0.81 -> -0.10, x +0.23 now / +0.33 old), read as a share of 1.64. Fixed: a bubble lower than at the stop before is left out, and 2.5 yd is judged only where it was read. Load errors at the reloads: Visions/RangeLooks.lua:2274 (200 locals), claimed by "Support: game quest tracker over FlareUI's". |
| 4 | 2026-12-10 | qbe33 shoulderclose (forever, level 37 druid, Stranglethorn) | Confirm run, 4 PASS, 0 errors. Now 1.00/0.99/0.99/0.99 at 5/4/3.5/3 yd, old 0.92/0.75 at 3.5/3; 2.5 yd left out on this character (the bubble fell: y 0.80 -> -0.15), as built. No jump (now 0.004, old 0.006 a frame). Shots at 2.5/2/1.5 yd: the druid's model faded nearly out, its outline left of the middle. | Nothing. 4 runs: run 1 lost to the bubble's limits, run 3 to the druid's (both the test's, both fixed). |
