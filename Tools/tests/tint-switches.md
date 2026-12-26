# Tint switches: test ledger
Goal: the Zones, Time of day and Color tint switches do what the pages say, and the pages say what the game draws.
Code: Atmosphere/Tint.lua (TimeLook), Style/TintStyle.lua (Shown, UpdatePreview, RefreshRecipe), Core.lua effectAsk; test Dev/TintSwitchesTest.lua (`/cine debug tintswitches`)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Time of day off: does the game draw nothing (effectWanted.tint false, level 0, Color tint not drawn) in all 4 states with it off? | forever | YES, all 4 (wanted false, level 0, Color tint not drawn) | run 2 qdb55 | read from Core.lua:6762, mirrored (not run) in tintswitchesmatrix |
| Q2 | Clicking each real switch (no refresh by the test): do the Time of day page's line and pills follow, in all 8 states? | forever | YES, all 8, plus the draw (look and Color tint) | run 2 qdb55 | offline stand-in clicks scripts, the game's repaint is not run |
| Q3 | Every switch on: the Zones page says "Zone + time of day" (the user's screenshot said "Time of day", cause unknown) | forever | YES in runs 1 and 2 (shots 195956, 201447): the earlier "Time of day" did not reproduce, cause not known | runs 1, 2 | audit 2026-12-18; saved values were zonetime / true / true |
| Q4 | Zones off keeps the red Night: the same Night drawn as with Zones on | forever | YES, identical 0.892 0.722 0.737 both ways | run 2 qdb55 | tintzonesoffmatrix (getters only, not the draw) |
| Q5 | (Since 2026-12-26 each switch is its own part alone: Q1's rule is replaced.) All 8 switch states: is each part drawn, and named on the page, by its own switch only? | forever | YES, all 8, drawn and named (Color tint alone reads "Color tint") | run 4 qf8e4; tintparts, tintswitchesmatrix offline |
| Q6 | Atmosphere's rows: Time of day, Zones, Color tint on one level, each menu writing its own switch and tick only? | forever | YES, one level, each menu moved only its own two settings | run 4 qf8e4; tintparts offline |
| Q7 | Color tint on Always, the rest on CineMode: CineMode off leaves the Color tint alone, on brings all back; Zones alone on Always? | forever | YES, both ways | run 4 qf8e4; tintparts offline |
| Q8 | The Color tint page's Show in pill opens the row and looks right? | forever | YES, shot 002232 | run 4 qf8e4; tintpages offline |
| Q9 | The Time of day page off and on again: is the stray scrollbar gone (scroll range 0)? | forever | YES, 513 long and range 0 before and after | run 5 q75a6; cause found offline: the off page's cover hung from the page's bottom and was counted in its length, +16 a refresh (seen in run 2's and run 4's shots); tintswitcheskit, pagecoverlength |

## Reevaluation before run 4
(The session's run 4; this ledger's run 5.)
- Broke: nothing in the plan. Q1-Q8 are closed; run qf8e4's shots showed a separate, older bug, the stray scrollbar (Q9).
- Unknown: Q9 only: does the game's own scroll range read 0 once the page is off and on again? Cause and fix are proven offline (the old code fails tintswitcheskit and pagecoverlength, the new passes).
- Covers: yes, all of it: step `length` reads the range before and after, and takes a shot. No other step runs again.

## Plan tree
Q3 matches: the "Time of day" report was a stale page (a build before the reload), nothing to fix. Q3 shows "Time of day": the log has the db values, the strip text and the draw; read them before any change. Q1/Q2 FAIL: the offending state is named in the verdict. Retail not needed (user, 2026-12-18).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-18 | qefde `/cine debug tintswitches` | Q3 (the Zones page says "Zone + time of day" with every switch on, 19:59:55). Q1, Q2, Q4: nothing | The test's switch finder found none of the three switches in the game (offline it did), so no state was ever clicked and the 59 FAILs are the test's. Fix: the finder also searches the settings window and UIParent, the first miss stops the step, and the miss logs every frame with that key |
| 2 | 2026-12-18 | qdb55 `/cine debug tintswitches` | Q1, Q2, Q3, Q4: 70 PASS, 0 errors, 5 shots opened | nothing open. The three long steps are marked proven; `full` runs them again |
| 3 | 2026-12-18 | q1a37 `/cine debug tintswitches 1 3` | The Zones page note: 9 PASS, 0 errors; both shots opened (the line "Right now: None (Time of day is off: no tint shows)" fits whole on the card; every switch on still "Zone + time of day") | nothing open |
| 4 | 2026-12-26 | qf8e4 `/cine debug tintswitches` | Q5, Q6, Q7, Q8: 77 PASS, 0 errors, 7 shots opened | Retail not run in game (offline passes on both) |
| 5 | 2026-12-26 | q75a6 `/cine debug tintswitches length` | Q9: 3 PASS, 0 errors, shot opened | nothing open; the Cursor page's same fix is proven offline only |
