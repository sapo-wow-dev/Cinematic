# Four v2.1.55 fixes in game: test ledger
Goal: the four player fixes of v2.1.55 that shipped with offline checks only, seen working in the game.
Code: Frames.lua (47e4d8d9), Options.lua + Camera/CameraRows.lua (a71f3304), Camera/CameraManager.lua + Profiles/Profiles.lua (32fd82a6), Visions/CardsPage.lua + Visions/SleepingBag.lua (18d8c572). Test: Dev/CheckupFixesTest.lua (`/cine debug checkupfixes`, hands off, about a minute and a half). Offline: Tools/offline/checkupfixeskit.lua. Smoke checks: four in Dev/Prerelease.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | The Player frame's Show in row following the Pet frame's or the Totem timers' (as they start, and following None): every list answers, the game runs on | both | yes, 180 answers in game | run 1 step 1; followloopmatrix.lua |
| Q2 | Set for real, the Player frame shows or fades as it did before it followed | forever | yes: 1.00 ticked, 0.00 unticked, all three choices | run 1 step 1 |
| Q3 | That choice loaded with its profile, as a login does | both | yes by a profile switch; a real login not tried (no /reload in the test) | run 1 step 1 |
| Q4 | Reset page on Scenes keeps your own trigger's and a copy's ticks and rule, a built-in row goes back; Threat percent's rule goes back | both | yes | run 1 step 2; resetyoursmatrix.lua |
| Q5 | A camera's switch, clicked: off on one profile, off and on on another, on again on the first gives just the scenes that were on | both | yes: 01, off, 01 again (the chat camera) | run 1 step 3; groupkeptmatrix.lua |
| Q6 | The Sleeping bag's Reset all, clicked: Align back to Center, the line drawn in the middle | forever (no bag on retail) | yes: 0.0 px off, both shots seen | run 1 step 4; cardresetownmatrix.lua |
| Q7 | Everything put back: settings, profiles, game settings | both | yes offline, also when stopped, on an error and on a /reload in each of the 5 steps; in game too | run 1 step 5; the two screenshot settings by the kit, after the last step |

## Offline proof (2026-12-12, checkupfixeskit.lua, both clients)
- Today's code, the v2.1.55 release (f4a82ff0), and today's code with the player's real saved settings: all pass. Retail leaves the bag step out.
- The code just before the four fixes (1a3ba787) and v2.1.54: each step and each smoke check FAILs, nothing hangs, everything is put back.
- On v2.1.54 two fail for another reason than the fix's, as those parts weren't out yet: the camera tiles have no switch to click, and the bag line's Align did nothing. 1a3ba787 fails for the fixes' own reasons.
- The own-trigger check first passed on the old code: the trigger was made after the Scenes page, which only knows the rows there were as it was made. The test now puts the trigger's rows on the page, as a login does. The kit asks for that failure by name.

## Plan tree
- Q1 no: the guard cuts the circle and the choice is never set for real. Next: the row the log names, in ns.FollowKey.
- Q2 no with Q1 yes: the levels before and after are in the log; "ticked and unticked look the same" means something else showed the frame (a target, the mouse), so the check says little.
- Q4 to Q6 no: the log names each list, scene or setting. Q6's line off the middle with Align Center: where the line is placed, not the reset.
- Q7 no: the log names the setting; the undo is tried again at the next login.
- A fix that doesn't work: cause and planned fix to the user first, no player code changed.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q2732) | 2026-12-12, Forever, level 39 druid, Elwynn, CineMode on | checkupfixes | Q1 to Q7: 37 pass, 1 fail, no errors, both shots seen | Nothing for the fixes. The fail was the test's: step 5 compared the game's settings while the kit still had screenshots on png (it puts jpeg back after the last step). Those two are left to the kit now. The stand-in listed no game settings, so offline couldn't see it: it has those two now, and fails the same way on the test as it was. Retail not run in game |
