# Follow HUD: test ledger
Goal: the frames that slide with you over the shoulder are a choice on the Shoulder Cam page's Follow HUD tab, off to start with, on any Edit Mode layout, with your player frame or the Personal Resource Display up in fights.
Code: Profiles/FollowHud.lua, Camera/ShoulderCam.lua (the tab; drive.side: the slide's stop), Migrations.lua (followHudKeepV1); Dev/FollowHudTest.lua (`/cine debug followtest`)
(The rows' own Up/down and Left/right: Tools/tests/shoulder-follow-hud-rows.md.)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | The tab in game: ticked as a player does, Your health and power usable, its menu open, nothing over either? | forever | YES (three shots clean) | q91fb step page |
| Q2 | The slide stops before your player frame's drawn edge, both shoulders, the frames on your body (spell alerts, Range Vision's mark) all the way? | forever | offline YES, every state, both clients; in game nothing touched yours, but the whole slide (145) ended 72 short, so the stop had nothing to do; at 40% off the middle (258.9) still 9 clear; at 40% and All frames' Left/right at -60: YES, stopped 4.4 short (-204 of -226.9) | shoulderfollowmatrix.lua player-stop; q77ff |
| Q3 | In a fight: the Personal Resource Display pick brings it up and not your player frame; Player frame the other way round, changed in the same fight? | forever | Picked before the fight: YES, both (yours up in 0.2 s). Player frame picked in it: YES, up in 0.1 s; q91fb's alpha 0 was the test's misread (GetEffectiveAlpha is nil on it, taken as 0). The display picked in it with the game's off: NO, neither was up till the fight ended. Fixed: yours stays up till then, the menu shows the pick: YES, and the display on after it | q91fb, q0e47, q77ff step fight; followhud.lua part 9 |
| Q7 | The display pick: your hidden player frame doesn't stop the slide, though the game won't say its alpha? | both | YES: offline both, in game forever (-226.9 of -226.9, yours at 0 with its effective alpha nil) | shoulderfollowmatrix.lua mine=unsaid; q77ff |
| Q4 | Off: every setting it changed back, the game's display too, but not what the player changed since? | both | YES: offline both clients, in game forever | followhud.lua; q91fb step off |
| Q5 | Existing players: Shoulder Cam on keeps the slide (live, saved profiles, reset points, backups, older shared codes); off gets the new default? | both | offline YES | followhudkeep.lua, upgrade-check.py |
| Q6 | What the stop costs? | both | offline: a full look (4 a second standing still, every frame as the camera moves) goes from 0.045 to 0.07 ms, 3 places read, no garbage; nothing with the camera behind you | shoulderfollowmatrix.lua player-stop cost |

## Plan tree
- Q2 no: the log has every frame's edges, yours by piece of art, and the slide: wrong piece of art -> drive.side.ART; a frame not counted -> Counts.
- Q3 no: the state line has the fight rows, prdOn and the game's setting: a row wrong -> the modules; rows right -> the fading.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-13 | followtest page slide fight off (queue q1ffb) | nothing: started in a fight (druid, Riverglades), stopped on its first line | The test quit in a fight where it could wait. Fixed: each step waits for the fight to end |
| 2 | 2026-12-13 | followtest page slide fight off (queue q91fb) | Q1, Q4; Q3's display half: 19 pass, 1 fail, 0 errors (druid 39, Riverglades) | Q2: the slide was short of your frame, knowable from the offset (now a stage at 40%). Q3: one read at 2 s couldn't tell late from misread (now ten a second), and the pick made before a fight was left out |
| 3 | 2026-12-13 | followtest slide fight (queue q0e47) | Q3's Player frame half, and why q91fb read 0: 11 pass, 2 fail, 1 skip, 0 errors (druid 39, Riverglades) | Q2: 40% off the middle still left 9 units, knowable from q91fb's edges (145 and 72 clear). Q3: the display picked in a fight left no health on screen, a real bug, fixed |
| 4 | 2026-12-13 | followtest slide fight (queue q77ff) | Q2, Q3, Q7: 10 pass, 0 fail, 0 errors (druid 39, Riverglades) | nothing open on forever; retail and another addon's player frame offline only |

## Reevaluation before run 4
- Broke: that 40% would put the HUD over your player frame (the frames' places from q91fb said it wouldn't), and that the display could come on in a fight.
- Unknown: the stop acting in game (Q2); your frame staying up when the display is picked in a fight, and the display on after it (Q3); the display pick's slide going all the way past your hidden frame (Q7).
- Covers: step slide: Q2 (40% and -60 more: about 50 units too far without the stop) and Q7, hands off; step fight: Q3, one fight. Not covered: retail (offline only), another addon's player frame (offline only).
