# Settings page stopped partway: test ledger
Goal: a settings page whose build the game stops partway (an error, "script ran too long") is put back, not left half made: its ns calls as before, its added frames hidden, a /reload note, its icons and tabs doing nothing (fix card Tools/audits/2026-12-11-lazy-page-fail.md).
Code: Options.lua (lazyPages.Run, Snapshot, Close, PutBack, Add), UI/FrameLinks.lua, Style/GeneralStyle.lua; offline Tools/offline/lazypagefailmatrix.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A build stopped partway in game (a raise from ns.PageBuildStep, as offline): page put back, note shown, its icons and tabs quiet, no Lua error but the one report of the stop? | forever | YES: HUD stopped at its 30th step with the settings open and the gamepad UI on (2 navigation panels active): calls back, note shown, icons and OpenFramesSection quiet, the stop reported once, 0 errors, 0 blocked | run 1 (q199a) step opened |
| Q2 | Where the /reload note sits on a real page (HUD, Nameplates): readable, not under the hub's top row or the page's own title? (Shot.) | forever | YES: mid-page, one readable line, clear of Nameplates' Show / Icons / Style tabs and the title bar; overlaps empty on both (gamepad UI off: with it on, opening by name bounces, rule forever.gamepad.opentocategory-bounces-back) | run 3 (q575b) |
| Q3 | Made ahead (the stepper, settings closed) and stopped partway, then opened: same as Q1? | forever | YES: Nameplates over 2 frames (3 ms), calls back, note, icons quiet, reported once | run 1 (q199a) step ahead |
| Q4 | What a build's snapshot costs in game: ms for the two ns walks at its start (offline 3.6 ms a copy under lupa) | forever | 0.72 ms a build, 3,980 ns keys | run 1 (q199a) step cost |

Widen the net: states: out of combat (pages aren't made ahead in fights; at once in one, the same code path). Clients: Forever (where the player hit it; retail runs the same lazyPages). Secrets: none read. Protection: kit counts deverror/BLOCKED; the stop is a raise, so exactly one reported error per stopped page is expected. Cost: the stopped page stays unusable till /reload: the test should pick a page and tell the player to /reload after.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-11 | q199a: /cine debug lazypagefail (hands off) | Q1, Q3, Q4; 18 PASS 4 FAIL, 0 errors, 0 blocked | Q2: the test opened each page with the settings open (the gamepad bounce, a known rule: test-bug) and as "HUD" (its open name is "Standard Frames"). Fixed: a step `shown` closes the settings first, opens by the page name, waits up to 5 s |
| 2 | 2026-12-11 | qd02d: /cine debug lazypagefail (hands off) | Q1 and Q3 again (17 PASS); 0 errors, 0 blocked | Q2: opened with the window shut first, still bounced to the Cinematic page (2 FAIL). Avoidable (missed-state): rule forever.gamepad.opentocategory-bounces-back already said "with the window shut first bounced too" and "gamepad UI off: no bounce"; I didn't read it before run 2. Fixed: Q2 moved to /cine debug lazypagenote, gamepad = false (the note's place doesn't depend on the input mode); lazypagefail's steps marked proven |
| 3 | 2026-12-11 | q575b: /cine debug lazypagenote (gamepad UI off, hands off) | Q2; 9 PASS 0 FAIL, 0 errors, 0 blocked; shots checked | none: every question answered in 3 runs |

Offline before run 1: `python -I Tools/offline/run.py Tools/offline/lazypagefailmatrix.lua forever|retail`, 24 cells each, every pin PASS; `audit.py diff --base c88608e6`: exactly the 12 stop=partway cells changed (the old code: HUD icons "attempt to index upvalue 'panel'", the player's error; Nameplates "attempt to call upvalue 'ShowTab'").
