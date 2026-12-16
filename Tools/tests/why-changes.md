# Who changes it log: test ledger
Goal: a player sees which addon changes or fights over a frame, beside the Why window.
Code: UI/WhyChanges.lua, UI/WhyPanel.lua, UI/Why.lua, Diagnostics.lua (NoteBlocked)
Kit test: /cine debug whychanges (Dev/WhyChangesTest.lua). Offline: Tools/offline/whychanges.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | hooksecurefunc on an action bar's SetAlpha/Show/Hide/SetShown/SetPoint/SetScale/SetParent clean through a fight (no BLOCKED, no error)? | forever | YES, errors +0, blocked +0 in a 23 s fight (CineMode's own fades ran) | q56a1 |
| Q2 | the game, Cinematic and an addon named right from real stacks? | forever | YES (q4e38): the stand-in named in 3.0 s from a real stack, Cinematic and the game told apart | q4e38 |
| Q3 | docked level with the window, as tall, covering nothing; stays up with the window shut? | forever | YES (q4e38): scrolled to the row, button inside the window, nothing covered | q4e38 |
| Q4 | a stand-in undoing CineMode's fade called a fight and its row marked? | forever | YES (q4e38): fight named, row marked 1 addon | q4e38 |
| Q5 | cost of a change's caller and of making the list? | forever | 4.7 us, 0.009 ms | q56a1 |

| Q6 | the Why window's Frame log button inside the window, covering nothing; the log docked as tall with the mode buttons? | forever | YES: inside the window, nothing covered, docked as tall | q925b |
| Q7 | every row's frame hooked clean (no BLOCKED, no error), the stand-in named on its own frame, the verdict counting the fight? | forever | YES: 176 frames, errors +0 blocked +0, fight named in 3.1 s on "Player frame", row marked | q925b |
| Q8 | cost of the frame log redrawn with a full log; hooked frames count | forever | 0.347 ms a redraw, 176 hooked; a CineMode switch-on floods it (1192 changes past the 40/s budget in 6 s) | q925b |
| Q9 | Recent's Frame fights line from the real finder (Conflicts.lua OnFrameFought), on login with nothing opened | forever | OPEN: offline pins NoteFight/NoteRefused only; the real finder fight is the AddonClash test's | |

| Q10 | CineMode switched on: its fades of ~170 frames are ONE fold line (no stack read for ours, almost nothing "too fast to read", q925b had 1192), it opens to the names, the fight is still found | forever | OPEN: offline pinned (section 13); in game: step `all` | |

## Plan tree
Q1 no -> leave out the hook the BLOCKED line names on protected frames (SetPoint/Show/Hide first), keep SetAlpha (known clean, q3b44) and the refused calls, which need no hook.
Q2 unknown for the game's -> say Unknown, as now.

## Not covered
A real addon's refused calls: SimpleSpellEfficiency 0.3.0-beta was loaded in q56a1 and nothing was blocked in that one fight; pretend ones are in the offline check. Retail in game.

## Runs
- q56a1 (Forever, 13/3): hooks clean in a fight, docking right, cost measured. Found: callers all read as Cinematic, the list not scrolled to the row; also found GetAlpha secret for good on PlayerFrame, so the alpha asked for is judged now. Missed offline because its made-up stacks had no brackets.
- q4e38 (Forever, steps 1-2, 15/0): Q2, Q3, Q4 answered. All five questions closed; the full run (`/cine debug whychanges full`) is the confirm run before a commit.
- q925b (Forever, step all, 16/0): Q6, Q7, Q8 answered: 176 frames hooked, the stand-in named on its frame in 3.1 s, redraw 0.347 ms; a CineMode switch-on skipped 1192 changes past the stack budget.
- q45c4 (Forever, step all, 18/0): the fold: one line of 156 frames, 0 skipped; opening it took 38.5 ms all at once. Its second shot showed the fold still open after a second click.
- q5de6 (Forever, step all, 19/1): the same second click, now asserted: FAIL (open true, 158 rows). Cause found offline, not in game: the step clicked a row it had kept from before; a newer line above the fold makes that row another line's, so the click does nothing. A test bug; section 13 of the offline check now pins it (kept row vs row found again).

## Reevaluation before run 4
Broke: the in-game step's second click on a kept fold row (q45c4's shot, q5de6's FAIL): a test bug, found offline; the step now finds the row again at each click.
Unknown: the staged fill in game: how many frames it takes to read 156 names, and its worst single frame (names read plus the list drawn); whether a click shuts it cleanly mid-fill.
Covers: opening, shutting mid-fill, opening again and finishing, the second click, and the timing, in one run of step `all`, with Q10 again.
- q6a74 (Forever, step all, 24/0): the staged fill: the click 0.07 ms, 156 names read in 40 frames (0.41 s), worst single frame 1.60 ms (names plus the list drawn; q45c4/q5de6 did it in one: 38.5 / 25 ms); shut mid-fill at 66 of 156 and the fill stopped; the second click shuts. Its shot shows the newer "Player frame set its opacity" line above the fold (the cause of q5de6's FAIL). Q10 answered.
- (run 5, queued) lighter fill: a row already showing a name isn't redrawn; at most 3 new rows made a frame; the step logs the worst names-read and worst list-drawn apart and wants the worst frame under 1 ms.
- q5dbf (Forever, step all, 23/1): lighter fill: 156 names in 54 frames (0.62 s); worst single frame 1.34 ms (worst names read 0.58, worst list drawn 0.85); q6a74 was 1.60 in 40 frames. The only FAIL is the step's own goal (under 1 ms). Shut mid-fill at 39 of 156 stopped; the second click shuts it.
- (run 6, queued) measure only: the fill's per-frame trace (names, read, draw, rows made, how far) logged for the slowest six, the first three and the last ten frames; the step's limit is 2 ms until the cause of q5dbf's 0.85 ms draw is seen.
- qc31a (Forever, step all, 24/0): the fill trace: 156 names in 55 frames, worst frame 1.17 ms (read 0.54, draw 0.82). Draw grows with the rows already shown: 0.30 ms at 7 rows, 0.5-0.8 ms past 90; frames 1-3 (rows being made) were not the slow ones. Names read 0.35-0.54 ms for 3 names, so 0.12-0.18 ms a name.
- (run 7, queued) new-rows-only fill: a frame of the fill places just its new name rows when the list is as last drawn and the fold's names are its last rows (else the whole draw); the step logs how many frames took that way and wants the worst frame under 1 ms.

## Reevaluation before run 7
Broke: nothing found broken by q5dbf/qc31a: the fill works; only the 1 ms goal was missed (1.34, 1.17). 
Unknown: whether placing only the new rows brings the worst frame under 1 ms (draw scaled with rows, 0.30 ms at 7 to 0.82 at 100+); whether the fast path is taken on the game's list (the fold the last rows) or it falls back to the whole draw.
Covers: both in one run of step `all`: frames drawn fast, worst frame, read vs draw split, the trace of the slowest, second click, shut mid-fill.
- q3594 (Forever, step all, 23/2): new-rows-only fill: 155 names in 59 frames, 44 of 59 took the fast path; worst frame 1.40 ms (read 0.60, draw 0.89), no better than qc31a (1.17). FAIL: nearly every frame fast; FAIL: under 1 ms. Not known: which frames were the 15 full draws, why they fell back, and whether the fast frames themselves were cheap (the trace did not mark them).
- (run 8, queued) marks: each traced fill frame says fast or full and why not fast (no fast state, another fold, list changed, panel hidden, names off); the step logs the fast and full frames' mean and worst draw and the reasons. Verdicts are guards now (half fast, under 2 ms); the 1 ms goal is read from the log.
- q34ae (Forever, step all, 25/0): marks: 155 names in 53 frames (0.41 s), worst 1.40 ms = read 0.80 + draw 0.45 on a FAST frame (22). Fast frames 39: draw mean 0.31, worst 0.51 ms. Full frames 14, all "list changed" (a newer line bumped the version: the panel redraws it): draw mean 0.51, worst 0.87. Even the first fast frames (+3 rows, 10 rows shown) drew 0.27 ms. Not known: whether that fixed 0.27-0.3 ms is making the new rows (CreateFrame) or placing them. A name's read is 0.12-0.4 ms and the 0.4 ms budget is checked after each name, so a frame can read 0.8.
- Stopped at run 8 by the user's decision: the fill stays as built (worst frame 1.2 to 1.4 ms); the step's guard is 1.5 ms. Not tried: one name and one new row a frame (about 1 s to fill).
- q7e17 (Forever, step all, 25/0): the 1.5 ms guard passes: 155 names in 53 frames (0.41 s), worst frame 1.13 ms (read 0.63, draw 0.74); 37 of 53 frames fast (draw mean 0.27), 16 full (mean 0.46). Second click shuts it. Closed.
