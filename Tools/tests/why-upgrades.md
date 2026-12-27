# Why window upgrades (whytest upgrades), 2026-12-16

## Runs
- q2594 (Forever, run 1): chips overlapped Sort by 9 (fixed), no Comes back lines (step now ticks BGs & arenas on the row), a refused call read as "A fight over" (reworded), "LIKELY CAUSE ?" in the report (view or windowView). 4 Blizzard_PrivateAurasUI errors, not ours.
- qdadd (Forever, run 2): 7/7 parts. Shot: right after Show it the row still said HIDDEN under "Always is ticked".
- q5e09 (Forever, run 3): everything passed but `status`: the row was still hidden 1.5 s after the click, with ns.BumpSettings() in Show it. BumpSettings is not the cause.
- (run 4, q4c41, queued) probe: ns.WhyNote wrapped from the click on, logging each note for the row (target, row, follows, followsUp, alpha, cinematic, hovered, triggered, fightingShown).

## Reevaluation before run 4
Broke: the `status` check (the row HIDDEN 1.5 s after Show it). Not the settings stamp, not the fight cache (out of combat, CineMode on).
Not known: what the frames pass decides for the Pet frame after the tick (target 0 from which part), whether the pass runs at all in that second, whether the Pet frame having no pet matters.
Covers: the probe lines of one run answer all three; no code besides the Dev step changed.
- q2cda (Forever, run 5): the row picked now had its frame on screen (Action bar 1, mainbar). The pass was right: target 1 at 0.0 s, alpha 1 by 1.3 s. The list still read the row HIDDEN 1.5 s later, so the lag is in the list's status, not in the frames pass. Also `back` failed: the test wanted exactly "BGs & arenas", the row said "BGs & arenas, In combat, Tar enemy" (test too strict, fixed).
- (run 6, not queued) the probe logs every entry on the row (name, picked or not) and the check logs which entry the list used and whether it is the picked one.

## Reevaluation before run 6
Broke: `status` (list says HIDDEN while the picked entry's note says target 1); `back` (test bug).
Not known: whether the list reads another entry of the row (Action bar 1 has several) whose note says 0, or reads the picked one.
Covers: the per-entry probe lines and the entry line at the check settle it in one run.

# Why links (whylinks, B203), 2026-12-26
- q7ce2 (Forever, run 1): 8/8, 0 errors, all 15 shots opened. The card's Open settings on six rows, a card line and the window's button each land on the row, on screen. The first landing's shot (Player frame) has no glow on the row; the other seven have it. Settled: the links land in the real menu. Not run in game on retail (offline matrix only).

# Why Is It Hidden?, one page (whytest tabs fold rest upgrades), 2026-12-26
The window redrawn as a picture over one list (UI/WhyList.lua, Tools/why-one-page-plan.md). Rehearsed offline through the kit first.
Offline: whylist.lua (list, picture, Always show pairs), whylistmatrix.lua (every row's answer, same as before the change), Menu Lab clean.
Open for run 1 (Forever):
- Q1 the picture's boxes are where the real frames are, with round corners (the lab stretches them: no nine-slice there)
- Q2 lines, open part and labels fit by the game's own fonts
- Q3 Always show brings a real frame up within 1.5 s, and off puts it back
- Q4 the red box appears for a refused call on the Player frame
- qfdda (Forever, run 1): 3 pass, 1 fail, all 18 shots opened. Settled: Q1 (boxes in place, corners round), Q2 (lines fit), Q3 (Action bar 1 up in 1.4 s, off again), Q4 (red box). The fail is the test's own: fold went by the clock and a slow shot skipped the sixth look (hidden, open is what it needed); it goes one after another now.
- Changed after its shots: Player frame's seven long gray reasons pushed Always show off the list (now "N more"); a feature on and waiting looked the same as one off (now a dim green dot, "N ready"); "questtimer" had no name (Quest timer, beside the tracker); three or more on is "N on".
- Open for run 2 (Forever, tabs fold): Q5 the dim dots tell on from off by eye; Q6 Player frame open shows Always show without scrolling; Q7 all six looks of fold.
- qa303 (Forever, run 2): 2 pass, 0 fail, 0 errors of ours, all 13 shots opened. Settled: Q5 (dim dots, "10 ready"), Q6 (Player frame: "6 more", Always show in view), Q7 (six looks). Forever done.
- Open for run 3 (retail, tabs fold upgrades): Q8 the same window over retail's frames: boxes in place, lines fit, Always show up and back, red box.
- q8635 (retail) taken out of the queue: the user, 2026-12-26: "the forever one looks terrible. why are we doing retail before fixing here". The passes said it fit and worked, not that it looked right. No retail till they like Forever's.
- The picture is out (the user: "Build no picture: count first, then Showing and Hidden lists with reasons"). Real frames overlap, so it read as a mess; the mock had tidy places. Compared side by side with the approved image offline before the run.
- Open for run 3 (Forever, tabs upgrades): Q9 the look against the approved image; Q10 each frame is in the right list, the count the same; Q11 a frame Always show brings up stays under the mouse; Q12 reasons short (Health under 95%, the minimap's find).
- qb97c (Forever, run 3): 2 pass, 0 fail, 0 errors, all 14 shots opened (the last two are after the test, no window). Settled: Q9 (looks as the approved image), Q10, Q11 (Action bar 1 stayed in place with Always show on), Q12. Changed after: the minimap's find reads "Renato Gallina nearby", not the bare name (offline only). Waits for the user's word on the look; no retail before it.
- The user, 2026-12-26: "Queue the retail run". Open for it (retail, tabs fold upgrades): Q13 the same window over retail's frames: count and lists right, lines fit by its fonts, Always show up and back, red box, no error. Rehearsed offline on retail: the same as Forever's. The Log and Report: why-changes.md.
- q4217 (retail, run 6): 3 pass, 0 fail, 0 errors, all 18 shots opened. Q13 YES: looks as Forever's, nothing cut off or over another, Always show up and back (4 showing, then 3), the red box. The window is done on both clients.
