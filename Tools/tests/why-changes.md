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

# The log and the report in the Why window's look, 2026-12-26
Both mocks approved by the user ("Build both"). Offline: whychanges.lua (153), whyupgrades.lua (49, the report's panel), drawn and compared with the mocks; Menu Lab 0 new on both clients.
Found by drawing it offline: "put back 1 times" with 7 undos (Cinematic's fades in the fold passed no line); counted at each undo now.

## Reevaluation before run 4 (session "Page mock redesign": its 4th run, the first of these two panels)
Broke: nothing in the window's last run (qb97c, 2/2); this is new code beside it.
Unknown: Q13 the look of both against the mocks in the game's own fonts, nothing over another or cut off; Q14 the report over the log (Raise), its text selected and drawn (the lab doesn't draw an edit box's text); Q15 a real Ctrl+C reaches the edit box's OnKeyDown, "Copied" shows, the keyboard goes back to the game; Q16 the fight in the red box on the right frame, counted; Q17 the fold still fills under 1.5 ms a frame and what a redraw costs (q925b 0.347 ms).
Covers: all five in one run of `dock named all report`; one key press from the user (Ctrl+C).
- qad31 (Forever, dock named all report, 64/6): `dock` right (closed). Q13 no: a long red headline cut off with "..." (its check passed: it looked at the width, not IsTruncated), "questtimer" listed by its id. Q14 the text is there, selected, and fits; but the log came through under the report, both on level 1. Q16 yes. Q17 a redraw 0.082 ms; the fill 2.56 ms at worst, no frame the quick way: the "CineMode on" line after the fold (the log says those since 2026-12-19) switched it off. 44 changes too fast: a mage's health frames, our fade's step then the game's secret value for it, each with a stack. Q15 open: no Ctrl+C in 40 s, and nothing logged to tell a key not pressed from one not seen. Full's first gathering 55 ms, once a click.
  Fixed, each pinned offline (whychanges.lua, 163): the headline on two lines, the quick way with up to 12 rows after the fold, the secret step part of our fade, the log not drawn under the report and its level lower, Quest timer named. The step logs each key the report gets, waits with no limit, and has an "I pressed it" button.
- q3e99 (run 5, Forever, named all report, 59/2): Q15 YES (LCTRL then C logged, Copied, the keyboard given back; the user too: "ctrl c works"). Q13, Q14 YES: the headline on two lines, the report clean over the log, Quest timer named; all 8 shots looked at. 0 changes skipped (44 before). A redraw 0.091 ms. FAIL x2, one cause: the fill's worst frame 1.61 ms, 25 of 55 frames the quick way, the other 30 "list changed": a faded health frame drawn again at the same value counted as a change each time.
  Fixed after it, pinned offline (165): the same value of ours again on such a frame is no change; a fight over it is still found. In game: still to be seen, with the next run of step `all` (retail's), not a run of its own.
- The user liked Forever's look and asked for retail, 2026-12-26 ("Queue the retail run").

## Reevaluation before run 7 (session "Page mock redesign": runs 6 and 7, retail's first)
Broke: only the fold's fill in q3e99 (fixed, pinned offline). Rehearsed on retail offline: the same results as Forever's rehearsal, step by step.
Unknown: retail's own frames and fonts: Q18 the log docked, its headline, red box and Filter fit; Q19 the hooks clean on retail's protected frames (no BLOCKED, no error); Q20 CineMode's fades one fold, 5 skipped at most, the fill under 1.5 ms with the last fix; Q21 the report and a real Ctrl+C.
Covers: `dock named all report` answers all four; the window itself is whytest's run (why-upgrades.md). Two runs because they are two tests, not a second try.
- q1b10 (run 7, retail, dock named all report, 78/2): Q18, Q19, Q20, Q21 YES, 0 errors, all 9 shots opened. 156 frames hooked, 0 skipped, the fill 0.88 ms at worst with 51 of 51 frames the quick way (q3e99's fix seen), a redraw 0.178 ms, Full 37 ms. The 2 FAILs are the test's: the row was marked 2 addons, rightly (whytest's pretend refused calls on the Player frame, same session); it counts those now. No "Pick whose wins" there, rightly: no addon with an Addon Conflicts page was loaded.
  From the shots, no check caught it: retail undoes a fade over a second later, so one fight made a new line each second. While a frame is fought over its lines take more of the same for FIGHT_WINDOW (10 s). Pinned offline (a slow fight: 3 lines). Not seen in game.
