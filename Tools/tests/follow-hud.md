# Follow HUD: test ledger
Goal: the frames that slide with you over the shoulder are a choice on the Shoulder Cam page's Follow HUD tab, off to start with, on any Edit Mode layout. Only the slide: the Your health and power menu (Q1, Q3, Q4, Q7's picks) was removed before its release (the user, 2026-12-13: redundant).
Code: Camera/ShoulderCam.lua (the tab; drive.side: the slide's stop), Migrations.lua (followHudKeepV1, followHudPicksV1); Dev/FollowHudTest.lua (`/cine debug followtest`)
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
| Q11 | The menu gone: ticking changes no other setting; what a pick had changed goes back once; the display's row says Off in the game with the game's off, nothing over it? | both | offline YES: 8 starts each client, live, saved profiles, reset points, the other input's copy; in game YES: both row states clean in the shots, the tick changed nothing else | followhud.lua, shoulderpage.lua, Menu Lab (0 findings) |
| Q12 | Unticked while standing still: the frames back on their places? | both | q8ceb: NO, still at -100 / -192.1 2 s later. The tick never woke the resting driver (its next look, up to 1 s on), and in that run no look came at all; qcba4 (4 s) the same. Why none came: the game runs C_Timer more than 0.5 ms early by GetTime at times (twice in 6 s, q34a1), and the driver dropped that timer as an old one and asked no other. Fixed: every tick wakes it, and the last timer out, come early, is asked again. Offline YES; in game YES (0.0, 0.0 2 s after off) | shoulderdrivematrix.lua "ticked off and on", "looks at rest" |
| Q21 | The tab its own switch (no tick on it): its right-click slides the frames over and back at once, after a rest? The turn's row on the Turning tab: greyed with its note while the tab's off, usable and no note once on, nothing over either? | both | offline YES (shoulderpage, followhud, kitbatch7 tab); in game YES on Forever (q3f24: -100 and back to 0, four shots clean); retail offline only | followtest tab |

## Plan tree
- Q21 no: the failed verdict says which half: the slide -> the tab's hook (ns.tabSwitchHooks) not waking the driver; the row -> the note or greying not refreshed while the page shows.
- Q12 no: the DRIVE lines: next look overdue, timers out 0 = a timer lost; timers out 1+ = the game never ran it; come early above 0 = the guess was right.
- Q11 no: the log names the setting that changed, or the row's parts shown: the setting -> the tick's callback; the parts -> ns.PersonalDisplayOn's event.
- Q2 no: the log has every frame's edges, yours by piece of art, and the slide: wrong piece of art -> drive.side.ART; a frame not counted -> Counts.
- Q3 no: the state line has the fight rows, prdOn and the game's setting: a row wrong -> the modules; rows right -> the fading.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-13 | followtest page slide fight off (queue q1ffb) | nothing: started in a fight (druid, Riverglades), stopped on its first line | The test quit in a fight where it could wait. Fixed: each step waits for the fight to end |
| 2 | 2026-12-13 | followtest page slide fight off (queue q91fb) | Q1, Q4; Q3's display half: 19 pass, 1 fail, 0 errors (druid 39, Riverglades) | Q2: the slide was short of your frame, knowable from the offset (now a stage at 40%). Q3: one read at 2 s couldn't tell late from misread (now ten a second), and the pick made before a fight was left out |
| 3 | 2026-12-13 | followtest slide fight (queue q0e47) | Q3's Player frame half, and why q91fb read 0: 11 pass, 2 fail, 1 skip, 0 errors (druid 39, Riverglades) | Q2: 40% off the middle still left 9 units, knowable from q91fb's edges (145 and 72 clear). Q3: the display picked in a fight left no health on screen, a real bug, fixed |
| 4 | 2026-12-13 | followtest slide fight (queue q77ff) | Q2, Q3, Q7: 10 pass, 0 fail, 0 errors (druid 39, Riverglades) | nothing open on forever; retail and another addon's player frame offline only |
| 6 | 2026-12-13 | followtest page off (queue q8ceb) | Q11: 6 pass, 1 fail, 0 errors (druid 39, Stranglethorn) | Q12, new: the frames still slid after off. The log had no line on the resting driver (now DRIVE lines) |
| 8 | 2026-12-13 | followtest off (queue q34a1) | Q12: 2 pass, 0 fail, 0 errors (shaman 25, Darnassus): back at 0, 2 timers come early in 6 s at rest | retail offline only |
| 14 | 2026-12-13 | followtest tab, forever (queue q3f24) | Q21: 4 pass, 0 fail, 0 errors (shaman 25, Darnassus) | nothing open on forever; retail offline only |

## Reevaluation for step tab (2026-12-13)
- A changed page (the tick gone, the turn's row moved), not a repeat. Step tab alone, hands off, about 20 s, four shots.
- Not covered: retail (offline only); the turn itself, unchanged.


## Reevaluation before run 8
- Broke: off, checked before only right after the slide was turned on (q91fb), never after standing still a while.
- Unknown: that the frames go back at once in game; why no look came (DRIVE lines).
- Covers: step off alone, 6 s at rest first, hands off, about 10 s. Not covered: retail (offline only).

## Reevaluation before run 6
- A changed page (its menu gone, a new note), not a repeat: steps page and off, hands off, under half a minute. slide isn't in it: the menu's removal doesn't touch the stop.

## Reevaluation before run 4
- Broke: that 40% would put the HUD over your player frame (the frames' places from q91fb said it wouldn't), and that the display could come on in a fight.
- Unknown: the stop acting in game (Q2); your frame staying up when the display is picked in a fight, and the display on after it (Q3); the display pick's slide going all the way past your hidden frame (Q7).
- Covers: step slide: Q2 (40% and -60 more: about 50 units too far without the stop) and Q7, hands off; step fight: Q3, one fight. Not covered: retail (offline only), another addon's player frame (offline only).
