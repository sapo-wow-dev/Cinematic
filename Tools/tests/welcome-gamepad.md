# Welcome window with the controller: test ledger
Goal: a player on WoW Forever's gamepad UI can move around the welcome window (the revamp's switches and play icons) with the controller.
Code: Profiles/Welcome.lua (the window, global CinematicWelcome); Dev/WelcomePadTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the controller's cursor reach the welcome window as it is today? | forever | NO: inPanels false, managerListed false | run 1 step 1; rule forever.gamepad.roll-list |
| Q2 | Can addon code call FrameControlsManager:FrameShown(window) out of combat with no blocked line? | forever | YES: ok, no event, errors +0 blocked +0 | run 1 step 2; rule forever.gamepad.addon-frameshown |
| Q3 | Once registered, does SmartNavigation find the window's buttons? | forever | YES: 43 found (19 on screen), 2 scroll frames; cursor put on the X; the game's hint panel switched to Focus/Unfocus, Previous/Next Frame (shot 123926) | run 1 step 2 |
| Q4 | Does the stick (or D-pad) move the cursor across them? | forever | YES: 7 of the window's buttons visited in 12 s, none outside it. The pad reads showed the right stick (Camera/Cursor/Right) and PAD1 once; no left stick or D-pad in 24 reads at 0.2 s (a quick tap can fall between reads) | run 2 step 3 PASS |
| Q5 | Hiding the window: does the game clean up, or must we call FrameHidden? Controller back after? | forever | Hide alone: off SmartNavigation's panels, but still on the manager's list with the UI focused. FrameHidden: off both, core bindings back, UI unfocused | run 1 step 4 |
| Q6 | The revamped window hands itself over (PadJoin) on show, again on the page switch, and lets go (PadLeave) on close? | forever | YES: panel + listed on show, page 2 still the controller's, off both lists and core bindings back on close; nothing blocked | q9b7f steps 1, 2, 4 |
| Q7 | The Shoulder Cam row greyed with the gamepad line in game? | forever | YES (shot 143601) | q9b7f step 1 |

## Plan tree
- Q4: the pad was pushed and the cursor didn't move -> the window's buttons need something more (a test of SmartNavigation_MarkFrameFocusable / subsections, read the game's nav input code first). The pad wasn't pushed -> the step's wording was the problem; one more pass.
- Q4 moves: the revamp's window calls FrameShown on show and FrameHidden on hide (out of combat, gamepad UI on). The order the cursor visits (logged) shapes the grid's layout.
- Combat: the welcome window isn't opened in fights by the revamp; not tested.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-07 | welcomepad full (queue qe1b3) | Q1, Q2, Q3, Q5 | Q4: the cursor stayed on the X; the test didn't log what the pad sent, and "Done" didn't say whether it moved. Fixed: step 3 reads the pad (sticks, buttons) every 0.2 s and asks "It moved / It didn't move", left stick then D-pad |
| 2 | 2026-12-07 | welcomepad (steps 2-4, queue qfd17) | Q4; Q2, Q3, Q5 again | none. Test fix after: button labels read from their FontStrings (most logged as "") |
| 3 | 2026-12-07 | welcomepad (queue q9b7f, the revamped window) | Q6, Q7 | none: 18 pass. The cursor stays on the X across the page switch |
