# Settings page stopped partway: test ledger
Goal: a settings page whose build the game stops partway (an error, "script ran too long") is put back, not left half made: its ns calls as before, its added frames hidden, a /reload note, its icons and tabs doing nothing (fix card Tools/audits/2026-12-11-lazy-page-fail.md).
Code: Options.lua (lazyPages.Run, Snapshot, Close, PutBack, Add), UI/FrameLinks.lua, Style/GeneralStyle.lua; offline Tools/offline/lazypagefailmatrix.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A build stopped partway in game (a raise from ns.PageBuildStep, as offline): page put back, note shown, its icons and tabs quiet, no Lua error but the one report of the stop? | forever | open | |
| Q2 | Where the /reload note sits on a real page (HUD, Nameplates): readable, not under the hub's top row or the page's own title? (Shot.) | forever | open | |
| Q3 | Made ahead (the stepper, settings closed) and stopped partway, then opened: same as Q1? | forever | open | |
| Q4 | What a build's snapshot costs in game: ms for the two ns walks at its start (offline 3.6 ms a copy under lupa) | forever | open | |

Widen the net: states: out of combat (pages aren't made ahead in fights; at once in one, the same code path). Clients: Forever (where the player hit it; retail runs the same lazyPages). Secrets: none read. Protection: kit counts deverror/BLOCKED; the stop is a raise, so exactly one reported error per stopped page is expected. Cost: the stopped page stays unusable till /reload: the test should pick a page and tell the player to /reload after.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|

Offline before run 1: `python -I Tools/offline/run.py Tools/offline/lazypagefailmatrix.lua forever|retail`, 24 cells each, every pin PASS; `audit.py diff --base c88608e6`: exactly the 12 stop=partway cells changed (the old code: HUD icons "attempt to index upvalue 'panel'", the player's error; Nameplates "attempt to call upvalue 'ShowTab'").
