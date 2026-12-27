# Teleport Vision page: test ledger
Goal: the camera is a switch on Teleport Vision's page (no Departing scene), the portal plays on every real cast, the page as its mock.
Code: Atmosphere/TeleportVision.lua, Camera/CameraRows.lua, Camera/CustomTriggers.lua, Visions/FrameHider.lua, Migrations.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | After the update, does each kind of player keep their camera? | both | yes, 128 states | Tools/offline/teleportpagematrix.lua |
| Q2 | The page as the mock: rounded picture, clamped shade and edges, sliders, menu, eyes (the Menu Lab draws none of these) | forever | yes, 8 shots: rounded picture, smooth edges, sliders, menu, eye | q800a page |
| Q3 | The picture's cast plays and its loop goes off after | forever | yes, plays, then still with its loop off | q800a page |
| Q4 | The tele camera spins from the page | forever | yes by the shot (round to the front, lower, zoom 5.0 to 4.0); the verdict FAILED wrongly: it read ns.orbit.spin, which script-run cameras never set | q800a camera |
| Q5 | A real Hearthstone with Camera off: portal shows, camera still, cast bar fades and comes back (B63) | forever | yes: portal shown, cast bar down to 0.00 and back. "Camera still" read the same wrong value, so not proven by it; Q1 covers it offline | q800a cast |
| Q6 | A listed frame whose alpha reads secret (B251): held at 0 and given back through a real cast, no error | forever | yes: 7 pass, no errors; square and player frame gone in the cast's shot, back in the after shot | q57cc secret (run 2: chat line and shots) |

## Plan tree
Q6 an error -> its line is in the log; not back after -> the square's last alpha and the after shot say which half failed.
Q2 no -> a mask or size fix, from the shots. Q5 no portal -> ns.departCast and the page's setting are in the log. Nothing else needed to finish.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-24 | hearthtoys page camera cast (q800a, forever) | Q2 Q3 Q4 Q5: 18 pass, 1 false fail (fixed in the test) | nothing |
| 2 | 2026-12-27 18:15 | hearthtoys secret (q57cc, forever) | Q6: 7 pass, 0 fail, errors +0 (chat line and shots; its log was never saved) | nothing |
| 3 | 2026-12-27 18:20 | hearthtoys secret (q57cc again, another character) | nothing new, errors +0 | the test's fault: the cast began during the first shot and wasn't seen; fixed |
