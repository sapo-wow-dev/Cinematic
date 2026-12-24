# A Stop puts the zoom back: test ledger
Goal: a camera script's Stop (a fight, your camera, your walk) puts the zoom back to where it began at once, unless you scrolled; the auto-run camera was left zoomed out in fights (Discord #help 2026-12-23).
Code: Camera/CameraScripts.lua (Finish), Camera/QuestCam.lua (ns.QuestCamHoldZoomOut, now), Dev/ScriptZoomFloorTest.lua (`/cine debug zoomfloor stopback`), Tools/offline/scriptstopzoom.lua. Plan: Tools/camera-stop-zoom-back-plan.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Offline: fight Stop, no scroll: goal = start, at once; scrolled: none; 0.3 off: none; Run When it ends untouched | forever | YES, ALL PASS | scriptstopzoom.lua |
| Q2 | In game: a script out at 20 yd, a fight starts: the zoom is back at the start (within 0.6) 4 s later | forever | YES: the script ended (fight), zoom 20.0 -> 6.0 over 2.4 s, 16 commands, 'all done at 6.0'. (Read from the Dev log: the run's own verdict line wasn't saved yet at the time.) A camera Stop did the same once (20.0 -> 6.1); once, mouse held during the 2 s, it ended at 2.1 (open) | run 3, the Dev log |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-24 | zoomfloor stopback (q2d24) | Q2 partly: the CAMERA Stop (clicking the mob) put the zoom 20.0 -> 6.1 in 2.4 s, at once (zoom log) | the fight itself: the test's script was Stopped by the click on the mob first (camera rule), then you scrolled (14.8 s before the end), so the fight read 13.06 (test bug) |
| 2 | 2026-12-24 | zoomfloor stopback (q4561) | the camera Stop again (turning to the mob with the right button Stopped it; camera "ignore" isn't a camera action, it fell back to Stop): zoom asked 20 -> 6, the game ended at 2.1 after you held the mouse during the 2 s (11 commands asked -7.6, camera moved -17.9) | the fight Stop itself; and WHY the mouse-held zoom back overshoots (run 1 same path ended 6.1) |
| 3 | 2026-12-24 | zoomfloor stopback | Q2 from the log | the overshoot with the mouse held (run 2: 2.1 yd) |
