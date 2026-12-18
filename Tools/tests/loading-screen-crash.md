# Loading screen crashes (B88)
Goal: find out whether Cinematic's work as a loading screen starts can crash the game client (a player's report, 2026-12-17: frequent crashes teleporting or entering an instance, they stop with the addon off; client, version and addons unknown).
Code: Camera/CameraScripts.lua (heardFrame, ~3105: Suspend at LOADING_SCREEN_ENABLED / PLAYER_LEAVING_WORLD, Resume after), Dev/LoadingCamTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the client survive a loading screen with a camera script turning (Suspend's MoveViewLeftStop sends and camera speed CVar writes as the screen comes up)? | forever | open | audit 2026-12-18 |
| Q2 | Are the camera speed settings back to the player's own after the crossing and a stop? | forever | open | audit |
| Q3 | Does the script carry on after the screen (Resume) and with what speeds? | forever | open | audit |

## Plan tree
Q1 crash: the handler at CameraScripts.lua:3116 is the cause; stop sending the Stop calls during the screen (let the game's own stop at LEAVING_WORLD hold). Q1 survives: no proof against it; this path is cleared for a plain loading screen, still open for other addons and for retail.
Not covered by this run: other handlers (about 70 PLAYER_ENTERING_WORLD ones), retail, instance entry with a group.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q83e0 | 2026-12-18 | /cine debug loadingcam | Q1 survived ONE same-city hearth (LOADING_SCREEN_ENABLED/DISABLED only: no LEAVING_WORLD or ENTERING_WORLD came), 0 errors; Q2 yes (speeds 100/50/20 back after the stop); Q3 yes (script still playing at DISABLED, speeds 100) | The test waited on PLAYER_ENTERING_WORLD, which never came: hung until Skip (test-bug, fixed: also ends on LOADING_SCREEN_DISABLED, zone logged per event). A real world change (instance, portal to another zone) not crossed |
| q862d | 2026-12-18 | /cine debug loadingcam | Q1 survived a world change (hearth Riverglades to Stormwind: LOADING_SCREEN_ENABLED, LEAVING_WORLD, ENTERING_WORLD, DISABLED), 0 errors, speeds 100/50/20 before, during and after; Q2 yes | The script was no longer playing at LOADING_SCREEN_ENABLED (stopped in the 32 s before, while the hearth cast ran: not known by what), so Suspend at a world change was NOT exercised; only q83e0's same-city hearth had it. Open: which stops the script in a cast; Suspend under a world change |
