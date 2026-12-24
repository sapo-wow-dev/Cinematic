# Post-mortem: Addon support 2.0 tool
Date: 2026-12-23. Runs: 33 (budget 3), 8 wasted before the replay, 3 more avoidable after; runs 16 to 33 (the Addons page) below. Ledger: Tools/tests/supportlab.md

## Runs (from the queue's history)
  run 1 q5cc2 supportlab  | why first | answers: What does Learn score on each loaded supported addon with the Screen clue added (offline Code+Names was 67%)? Which gaps are Missed/Differs and which clue should have seen them? Does the window open, and do result/compare/ask show with the frame outline? How many ms is a Learn? | forever DONE pass=8 fail=0 skip=0  WASTED (setup)
  run 2 q0013 supportlab  | why setup | answers: What does Learn score across ten supported addons? For FishFry's ActionBar and FreeGridBars: not made yet, or not attributed (seen= in the log)? Which gaps (Missed/Differs/Extra) and which clue should have found each? | forever DONE pass=14 fail=1 skip=0  WASTED (test-bug)
  run 3 qab35 supportlab  | why test-bug | answers: Does the part show on Addons hub and every screen render there? With the votes in the gap lines: which clue disagrees on each Ask/Missed (FishFry LootFloaters, Polestar buttons, Guidelime)? Does collapsing numbered names keep HealKit under 15 s? | forever DONE pass=17 fail=0 skip=0  WASTED (test-bug)
  run 4 q9cc4 supportlab  | why test-bug | answers: Do the 12 single-vote asks become sure or same? Are the four shots free of the journal popup and header overlap? | forever DONE pass=18 fail=0 skip=0  WASTED (test-bug)
  run 5 q4f96 supportlab  | why test-bug | answers: Which of the 12 asks are hidden-and-sized, tiny or not made (seen:)? Do they now come out sure? Is the footer visible and the Compare note clean? | forever DONE pass=18 fail=0 skip=0  WASTED (test-bug)
  run 6 q4d85 supportlab  | why test-bug | answers: Do the ~40 Extras on HealForever and HealKit drop to about the real ones? Does any real Extra get hidden by the rule (FishFryCastTimerRing, GlassSocialMover, Guidelime lockBtn should stay)? | forever DONE pass=19 fail=0 skip=0  WASTED (test-bug)
  run 7 qcf4b supportlab  | why test-bug | answers: Do the HealForever and HealKit Extras drop? Do the real Extras stay? | forever DONE pass=19 fail=0 skip=0  WASTED (test-bug)
  run 8 q1fba supportlab  | why test-bug | answers: Do FishFryActionBar, GuidelimeOngoingWindow, GuidelimeArrow and ProcDocAuraContainer stop being unseen, and what do they become? | forever DONE pass=19 fail=0 skip=0  WASTED (test-bug)
  run 9 q49c8 supportlab  | why test-bug | answers: Does replay.py --check equal the game's score? Does the page show Needs a person and (n right)? Are all SLREC lines in the log? | forever DONE pass=19 fail=0 skip=0
  run 10 q6095 supportlab | why new-question | answers: replay still equals the game? Sure frames right? What does FreeGridBars get? | forever DONE pass=19 fail=0 skip=0
  run 11 qe499 supportlab | why new-question | answers: do answered asks become sure; Try/Undo; draft saved for write.py | forever DONE pass=24 fail=0 skip=0  (found: an answer left a frame on ask; Try could take the player's own frames off)
  run 12 q79e2 supportlab | why test-bug | answers: were the FGB frames already extras before Try; Undo spares the player's | forever DONE pass=24 fail=0 skip=0  WASTED (test-bug: run 11 logged no before-state)
  run 13 q8f44 supportlab | why new-question | answers: does write.py make a Support file from the saved draft | forever DONE pass=24 fail=0 skip=0  WASTED (test-bug: write.py read Cinematic.lua, the dev build saves CinematicDev.lua)
  run 14 q2a53 supportlab | why new-question | answers: does the written Support/FreeGridBars.lua load and score | forever DONE pass=16 fail=0 skip=1  WASTED (setup: the test never loaded FreeGridBars)
  run 15 q8c0a supportlab | why test-bug | answers: does rebuild score the written FreeGridBars support | forever DONE pass=18 fail=0 skip=1

## What went wrong
Runs 2 to 8 were each one clue or one display change tried in the game, and each could have been tried offline if the
census had been recorded:
- run 1: only 2 supported addons were loaded, and unseen hand names weren't counted: setup and a scoring hole.
- run 2: supported addons found by frame rows only (missed Questie, Glass, OneMoreQuest); HealKit hit the 4000-frame cap.
- run 3: the journal popup (ForeverDungeonJournal enabled by the test) covered every shot; "clues disagree" was a wrong label.
- run 4: the Screen vote skipped anchored frames, so nothing moved; no log field said why a frame had no vote.
- run 5: first run with a `seen:` state per frame; the Extras were false (unit buttons our name rules already follow).
- run 6: the parent/sibling rule matched hand rows by name; our support follows frames by name rules, so it did nothing.
- run 7: asked the live follow list: Extras cleared. Run 8: the missing names were never in the Code data (wrapper, pcall, `_G[x] =`).
Each run answered its question; the waste is that eight questions were asked one per run.

Runs 10 to 15 (the writer path):
- run 11: the test answered the asks "handle" without judging them; that exposed two real bugs (a person's answer left a frame
  on ask; Try recorded frames the player already had, so Undo could remove them) but logged no before-state, so run 12 was needed.
- run 13: write.py looked for Cinematic.lua; the dev build saves CinematicDev.lua (gaps.py had the same bug and was fixed in run 9).
  It also wrote guessed row words ("own row", "a bar row?") as `follows`, and read keys after the lines table as frames.
- run 14: the test's needed-addon list never included FreeGridBars, so the written support loaded but was not scored.
- The three answers were not judged: FGBOverlay (1920x1200), FGBMenu and FGBEditBar are probably windows. The written file was
  a test of the path and was removed, not shipped.

## What would have caught it before the run
- Recording the census in the first run and replaying it offline (as the replay-recordings rule says): runs 4 to 8 collapse into one.
- Reading how the hand support follows frames (`FadeFoundByName`, `ns.IsFaded`) before writing the Extras rule (run 6).
- Grepping each unseen frame's name in the addon's source before blaming timing (run 8's cause was a regex, seen in minutes).
- A log line that says why a frame did not vote (`seen: no frame`) from run 1 instead of run 5.

## Changes made because of it
- Dev/SupportLabTest.lua:68 writes one SLREC line per candidate frame; Dev/SupportLab.lua:195 and :341 let Learn run from
  records; Tools/supportlab/replay.py (+ Tools/offline/supportlabreplay.lua, SLV lines) replays a saved log offline,
  `--check` fails unless it equals the game, `--table` cross-tabs verdicts against our hand decisions. Run 9's replay equalled the game.
- First use: the replay settled code-only Asks (14 of 95 right) and the Sure rules (7 of 7 handled-by-hand, was 7 of 24) in
  one sitting, with no game run.
- Tools/supportlab/gaps.py:24 and replay.py read `Cinematic*.lua` (the log lives in CinematicDev.lua) and unescape quotes.
- Runs 10 to 15: a person's answer now settles a frame (Dev/SupportLab.lua, Fuse); Try skips frames the player already has;
  write.py reads Cinematic*.lua, writes `follows` only for a real row key, and parses only the lines table; the test's
  needed addons include FreeGridBars; the writer step logs before-state (SLWRITE).
- Before a writer-path run: read what the dev build saves and where (CinematicDev.lua), and log the before-state of anything Try changes.
- Rule for this feature's tests: a change to a clue is tried on the replay first; a game run is for the page and for addons not yet recorded.

## Runs 16 to 33 (the Addons page: list, detail, restyle, Find frames view)
Wasted per the queue: 16 (clipped pills), 24 and 25 (user redo of looks), 29 (two test errors), 32 (setup stopped). Avoidable
though each passed: 31 and 33 (a shot below the fold; a scroll offset kept across a view change).
- run 16/17: pills clipped; fit was judged by eye in the game, not by a size check on the text against its box.
- run 24 to 28: look changes (corners, hairlines, primary button, pencil column) each needed the user's eye; the Style Lab
  mock was not compared with the built page first (the "compare built page with mock" rule).
- run 29: "Done" was cleared by the redraw that ended Check all; the search test used a frame Cinematic itself owns, which the search
  never offers. Also the wash flapped: Options.lua's Layout hides and shows the part on each redraw, so OnShow/OnHide on a child
  fires every redraw. That is in the code and was knowable before the run; Menu Lab had already caught a related slip (managerTab
  read before its local was declared).
- run 31: the Check all shots showed only the top of the home; the Tools card sat below the fold. A shot of a thing must scroll to it.
- run 32: stopped at setup, none of the 11 addons loaded after the test's reload. Cause not found; run 33 with no change passed.
- run 33: the scroll offset check passed; the bug (a view opened at the previous view's scroll) came from the test scrolling for a shot.

## Changes made because of it (runs 16 to 33)
- Dev/SupportLabTest.lua:13 `ScrollTo(control)`: the shots of Check all scroll to the Tools card first, and the find step clicks
  Find frames from a scrolled home; its verdict "it opens at the top" reads the scroll frame.
- UI/AddonsPage.lua `panel.Refresh`: a new view scrolls the page to 0. "a redraw washes no row that was already there" and "a typed
  frame already on the list shows no Nothing found" are verdicts in the find step.
- Rule: never put state on a child's OnShow/OnHide on this page (Options.lua's Layout shows and hides it each redraw); set it in
  an Enter call. A test that screenshots a control scrolls to it first, and a view test starts from a scrolled page.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
