# Controls tabs, one page each: test ledger
Goal: Turning, Sway, Mouse and Wheel each a picture and one short card (the user's OK'd mock, Tools/controls-tabs-mock.src.html, over 27 Misty forest); Follow Turns the same since the user's "can follow turns get a background preview update?" (2026-12-25): you from behind, the forest all round you (the picture and its mirror).
Code: Camera/ControlsPage.lua (new), ShoulderCam.lua, MouseLook.lua, FollowTurns.lua, UI/CardKit.lua (spec.tab). Tests: Dev/ShoulderCamTest.lua (shoulderpage turning, controlstabs), CursorDriverTest.lua (mlmenu), FollowHudTest.lua (tab). Offline: controlspage.lua, shoulderpagekit.lua, shoulderpage.lua, mouselooktab.lua, headsway.lua, headswaynoticematrix.lua; the Menu Lab opens every line of each tab.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Is every old setting still there, on its own key? | both | YES | controlspage.lua |
| Q2 | Do the pages fit in long English, German, French, Russian, Chinese, Korean? | forever | YES (the shared Show in grid's heading in long English is older) | Menu Lab |
| Q3 | Do the innkeeper (SetCreature 6740) and the gnoll (display 384) load, and stand right in the forest? | both | YES, both load and stand on the ground with their names over them | run 1 |
| Q4 | Do the pictures play as a tab opens, and is everything clear of everything? | both | YES: Turning, Mouse and Wheel play; every control clear. Sway was off, so its moving picture is only proven offline (on needs a reload) | run 1 |
| Q5 | Is Misty forest's picture on retail? | retail | YES | run 1 |
| Q6 | Follow Turns: do you turn on the spot, does the forest wrap with no seam, are the keys readable on it? | both | YES: you turn on the spot, the keys are readable. The join was in a nearly black patch and a quarter turn ended on it: now the painting's bright middle, four to a turn | run 2 |

## Plan tree
Q3 no model: a display number for her as the gnoll has, nothing else changes. Standing wrong: the feet and heights in MakeView. Q5 no: another place for retail.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | q8eeb: shoulderpage setup turning controlstabs | Forever 13 pass, 1 fail; retail 12 pass, 2 fail. Q3 Q4 Q5. The fails: Sway's last + More row is below the window until you scroll (the test's, both clients); retail's setup found the Shoulder Cam paused by AFK (not this work) | Sway switched on: needs a reload |
| 2 | 2026-12-25 | qbc7b: followturns forest | retail 5 pass; Forever 4 pass, 1 fail (the player was running and turning, which takes over from the demo: the test skips that now). Q6 | the forest's new cut, seen offline only |
