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
| Q8 | Text on You's row, its Style page off (2026-12-13): the game's text copied in its own look at your spot, the row's sliders, the hint with that page on, the game's back unticked? | forever | offline YES (selftextstyle.lua "row:", shoulderfollowmatrix.lua text-spot, shoulderpage.lua); in game YES: the heal's text 215 px left of the middle, 217 asked (-180.8 at 1.2 px a unit), both row states clean in the shots, the game's back unticked | q1ef0 |
| Q9 | The cast bar late with the Cinematic layout off (the user, 2026-12-13): your first cast? | both | offline YES, fixed: left in the game's own place it has no anchor till first shown, so no hook of ours saw it come; mid-screen up to 57 frames, with nothing else that slides in the game's stack | shoulderdrivematrix.lua "first cast" (13 of 26 late before, 0 after) |
| Q10 | ...and the rest of the time, on Modern? | forever | offline: the stop. The swing timer (426 wide, shown at alpha 0: qe0e0) reached your player frame first and held the whole HUD at -100 while you're at -200. The user chose a stop for each frame; built: offline YES, the cast bar, essential and utility rows 200, the swing timer 100, both clients. In game: YES, each on its own (qbccb, you at -368: the swing timer -100, the cast bar -209, 4 short of yours, the rows all the way), but the bar glided to its stop for about 0.2 s as the cast began: the game puts it 33 higher than Vertical offset's drop has it, clear above your frame there, so its first look had no stop. Fixed: weighed at the height it's about to get (own-stop-cast layout=dropped: glides 153 to 200 before, at 153 after). That in game: YES, at -209 from its first frame, 0 of 336 frames off it (q757b). Not known: where the bar was on qbccb's last frame (not logged; it didn't happen again) | shoulderfollowmatrix.lua own-stop layout=modern (old code 100 100 100 100, new 200 200 100 200) |
| Q16 | Each frame's own stop: what's chained still moves as one, two side by side never cross (a stopped one holds the next), a cast starting causes no glide, on both shoulders, through zooms and swaps? | both | offline YES, every layout. Two limits, by design: in a chain the shown frames count first, so a cast bar wider than the PRD it rides on moves both as the cast starts; and before your first cast of a session on Forever the cast bar has no place, so a frame right beside it moves over as it first appears | shoulderfollowmatrix.lua own-stop, own-stop-cast |
| Q13 | On Modern, are the cast bar and swing timer hung on the game's stack each by itself (else they'd share a stop)? | forever | YES: both TOP on BottomManagedFrameContainer. And the cast bar's hidden place isn't the cast's (226 up, then 255), so a frame that comes up goes to its stop at once, no glide | qe0e0's log |
| Q14 | The cost of the separate stops? | both | offline: a full look on Modern's stack 0.050 to 0.059 ms, one place read more (the hidden cast bar), no garbage; three side by side 0.049 to 0.055. Again with the height fix in, 4 runs each in turn (the PC busier): 0.074 to 0.094, side by side 0.072 to 0.089 | shoulderfollowmatrix.lua own-stop cost, the old code and the new one in turn |
| Q15 | The old floating combat text code: nothing on Forever or with the row off; ticked mid-session works on retail? | both | offline YES: no event, no text hooked; the old code fails it | combattextfollowgate.lua |
| Q11 | The menu gone: ticking changes no other setting; what a pick had changed goes back once; the display's row says Off in the game with the game's off, nothing over it? | both | offline YES: 8 starts each client, live, saved profiles, reset points, the other input's copy; in game YES: both row states clean in the shots, the tick changed nothing else | followhud.lua, shoulderpage.lua, Menu Lab (0 findings) |
| Q12 | Unticked while standing still: the frames back on their places? | both | q8ceb: NO, still at -100 / -192.1 2 s later. The tick never woke the resting driver (its next look, up to 1 s on), and in that run no look came at all; qcba4 (4 s) the same. Why none came: the game runs C_Timer more than 0.5 ms early by GetTime at times (twice in 6 s, q34a1), and the driver dropped that timer as an old one and asked no other. Fixed: every tick wakes it, and the last timer out, come early, is asked again. Offline YES; in game YES (0.0, 0.0 2 s after off) | shoulderdrivematrix.lua "ticked off and on", "looks at rest" |
| Q17 | A frame of yours right beside the cast bar moves over as your first cast of a session begins (Q16's limit): can it happen in a real layout, and closed? | both | YES it can: the bar left in the game's place, your frame at its height beside it, and you far enough to the side (or your player frame near enough) for the bar to stop. On later casts too, once the stack's height changed since the last. Fixed: the hidden bar's place worked out from the game's stack, its top + 10 + 8, the bar always topmost (read in the game's code, and it fits qe0e0: 237 + 18 = 255, and qeb51: 35 + 8 = 43 with nothing else in the stack). Offline YES; in game: retail YES (q0329: 352.0 for 352.0, the neighbor moved 0.0); forever YES (q6e45: 353.0 for 353.0, moved 0.0) | shoulderfollowmatrix.lua own-stop-cast layout=stack, stack alone (31 before, 0 after) |
| Q18 | A cast bar hung on a narrower display moves both as a cast starts (Q16's other limit): closed? | both | Fixed: a hidden cast bar counts in its chain too, unless another addon has put it away; no other hidden frame does. The cost: the display stops earlier all the time, by what the bar sticks out (50 of 163 in the matrix). Offline YES; in game: retail YES (q92c2: both at -75.6, 0.0 moved as the bar came up, 4.4 short of yours; the bar shown by the test, not a cast); forever YES (q6e45: -75.7, 0.0 moved) | shoulderfollowmatrix.lua own-stop layout=chain, chain gone, chain other; own-stop-cast layout=chain (glides 50 before, 0 after) |
| Q19 | The stops and the combat text code on retail; the left shoulder? | retail, both | offline YES; in game: retail YES (q0329 the stops and the left shoulder, q92c2 the combat text: off nothing seen; ticked mid-session 34 of 34 moves followed, drawn at -321.8 for your -321.8; unticked its own place). Its messages were the test's, not a fight's. Forever's left shoulder YES (q6e45) | followtest slide, beside, chain, combattext |
| Q20 | Your player frame down in fights, and the game sets its alpha by your secret health or mana (Keep up, Forever): does the HUD stop for it? | forever | YES, on purpose: addons can't tell whether it's up, so it counts as up. Offline YES. In game YES (q12bb, the same shaman as q6e45: ours exactly 0, the game sets its alpha by mana under 0.5) | shoulderfollowmatrix.lua mine=unsaid game; followtest slide |
| Q21 | The tab its own switch (no tick on it): its right-click slides the frames over and back at once, after a rest? The turn's row on the Turning tab: greyed with its note while the tab's off, usable and no note once on, nothing over either? | both | offline YES (shoulderpage, followhud, kitbatch7 tab); in game YES on Forever (q3f24: -100 and back to 0, four shots clean); retail offline only | followtest tab |

## Plan tree
- Q21 no: the failed verdict says which half: the slide -> the tab's hook (ns.tabSwitchHooks) not waking the driver; the row -> the note or greying not refreshed while the page shows.
- Q17 no: the log has the stack's box, the worked out place and the bar's own: a frame of the stack under the bar with its own padding -> read it; the display moved though the places agree -> the bar wasn't counted (the line's "the game will show it").
- Q18 no: the hidden bar's box against the shown one's.
- Q19 no: the combat text lines say which half: not on -> Update; on but not hooked -> the client makes its texts another way; hooked but not moved -> secret places, or AdjustPointsOffset.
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
| 5 | 2026-12-13 | followtest text (queue q1ef0) | Q8: 5 pass, 1 fail (the test's misread), 0 errors (druid 39, Riverglades) | nothing open: the fail read a secret place (GetPoint of a text with secret words); the shot gave it. The step now goes by the board's spot |
| 6 | 2026-12-13 | followtest page off (queue q8ceb) | Q11: 6 pass, 1 fail, 0 errors (druid 39, Stranglethorn) | Q12, new: the frames still slid after off. The log had no line on the resting driver (now DRIVE lines) |
| 7 | 2026-12-13 | followtest cast (queue qbccb) | Q10's stops: 4 pass, 1 fail (a real one), 0 errors (mage 6, Stormwind) | Q10's glide: a real fault, fixed. Knowable before: the offline scenes had no Vertical offset drop (33 in this run). The last frame's place: the test compared with it but didn't log it (now each change of place is) |
| 8 | 2026-12-13 | followtest off (queue q34a1) | Q12: 2 pass, 0 fail, 0 errors (shaman 25, Darnassus): back at 0, 2 timers come early in 6 s at rest | retail offline only |
| 9 | 2026-12-13 | followtest cast (queue q757b) | Q10: 6 pass, 0 fail, 0 errors (shaman 25, Darnassus) | nothing open on forever; retail, the left shoulder and side by side frames offline only |
| 10 | 2026-12-13 | followtest slide beside chain combattext, retail (queue q0329) | Q17 on retail, the stops and the left shoulder there (Q19): 15 pass, 0 errors (shaman 90, Silvermoon): slide stopped 4 short; the bar's first cast of the session came up at 352.0, worked out 352.0, at its place from its first frame, 4 short of yours, the display 4.3 short of it and not moved (0.0) | Q18 and the combat text: chain stopped on its setup. Which of its five conditions wasn't so isn't known: they were one check. Now each is logged, the bar waited for |
| 11 | 2026-12-13 | followtest chain combattext, retail (queue q92c2) | Q18 and Q19's combat text on retail: 14 pass, 0 fail, 0 errors (shaman 90, Silvermoon) | nothing open on retail but a real fight's messages. The shots don't show your player frame (faded out of a fight): its edges are from the log. What stopped q0329 still isn't known: here the bar was hidden and the display up by themselves |
| 12 | 2026-12-13 | followtest slide beside chain, forever (queue q6e45) | Q17, Q18 and the left shoulder on Forever: 24 pass, 1 fail, 0 errors (shaman 25, Darnassus) | Q20, new: with yours down in fights the HUD still stopped (-40 of -384.1). The step expected the whole slide whatever set the frame's alpha, and didn't log what did. Knowable before: the code says it. Both fixed |
| 13 | 2026-12-13 | followtest slide, forever (queue q12bb) | Q20: 6 pass, 0 fail, 0 errors (shaman 25, Darnassus): the frame kept by secret mana, the HUD 3.7 short of it on purpose | nothing open but a real fight's combat text on retail, and what stopped q0329's setup |
| 14 | 2026-12-13 | followtest tab, forever (queue q3f24) | Q21: 4 pass, 0 fail, 0 errors (shaman 25, Darnassus) | nothing open on forever; retail offline only |

## Reevaluation for step tab (2026-12-13)
- A changed page (the tick gone, the turn's row moved), not a repeat. Step tab alone, hands off, about 20 s, four shots.
- Not covered: retail (offline only); the turn itself, unchanged.

## Reevaluation before run 11
- Broke: that chain's setup (the bar hidden, the display up) holds right after beside.
- Unknown: which of the two wasn't so; Q18 on both clients; the combat text on retail; all three on Forever (queued, q6e45, with the fixed steps).
- Covers: chain and combattext alone on retail, hands off; each state logged and put right by the test if it isn't so. Not covered: as before run 10.

## Reevaluation before run 10
- Broke: nothing from run 9. The user asked for the limits and the untested cases closed (Q17-Q19).
- Unknown: the bar's place from the stack against the game's own (Q17); a bar hung on the display by Edit Mode, its hidden place and its shown one the same (Q18); all of retail: the bar's place before its first cast, the stops, the combat text's parts (Q19).
- Covers: one run on each client. Forever: slide, beside (one cast; left shoulder, side by side, Q17), chain (Q18). Retail: the same and combattext. Both run whole offline first (followhudsteps.lua), each made to fail. Not covered: another addon's cast bar (offline only), messages the game makes in a fight on retail (the test gives its own).

## Reevaluation before run 8
- Broke: off, checked before only right after the slide was turned on (q91fb), never after standing still a while.
- Unknown: that the frames go back at once in game; why no look came (DRIVE lines).
- Covers: step off alone, 6 s at rest first, hands off, about 10 s. Not covered: retail (offline only).

## Reevaluation before run 6
- A changed page (its menu gone, a new note), not a repeat: steps page and off, hands off, under half a minute. slide isn't in it: the menu's removal doesn't touch the stop.

## Reevaluation before run 9
- Broke: that the cast bar's height as the game places it is the one it's seen at (Vertical offset drops it), and judging by the last frame.
- Unknown: the bar at its place from its first frame in game, and what moved it on qbccb's last frame.
- Covers: step cast again, one cast: each change of place with its slide, stop, anchor, alpha and whether you're still casting. Not covered: retail, side by side frames and the left shoulder (offline only).

## Reevaluation before run 7
- Broke: that one stop for every frame would do (Q10): the widest frame, see-through, held the rest.
- Unknown: whether each stops on its own in game on Modern, and whether the bar is at its place from a cast's first frame (Q10).
- Covers: step cast: both, one cast; the bar's middle read every frame. Not covered: retail, side by side frames and the left shoulder (offline only).

## Reevaluation before run 5
- A new part (the Text on You row), not a repeat: runs 1-4 closed everything before it. One step, one action (a heal or a hit).

## Reevaluation before run 4
- Broke: that 40% would put the HUD over your player frame (the frames' places from q91fb said it wouldn't), and that the display could come on in a fight.
- Unknown: the stop acting in game (Q2); your frame staying up when the display is picked in a fight, and the display on after it (Q3); the display pick's slide going all the way past your hidden frame (Q7).
- Covers: step slide: Q2 (40% and -60 more: about 50 units too far without the stop) and Q7, hands off; step fight: Q3, one fight. Not covered: retail (offline only), another addon's player frame (offline only).
