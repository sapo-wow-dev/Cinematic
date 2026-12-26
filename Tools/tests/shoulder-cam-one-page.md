# Shoulder Cam, one page: test ledger
Goal: the Shoulder Cam's four tabs are one page (the user's OK'd mock, Tools/shoulder-cam-one-page-mock.src.html), with a picture you drag yourself in; a player whose Cameras tab was off keeps what that did.
Code: Camera/ShoulderPage.lua, ShoulderCalibrate.lua, ShoulderCam.lua, Migrations.lua (shoulderPageV1), Profiles/Share.lua (20270110); Dev/ShoulderCamTest.lua (shoulderpage), Dev/FollowHudTest.lua. Offline: shoulderpage.lua, shoulderpagekeep.lua, followhud.lua, calibratesizematrix.lua, shoulderallow*matrix.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Do the old tabs' switches keep what they did? | both | YES: only Cameras' did anything; off, no camera is ticked | shoulderpagekeep.lua |
| Q2 | Does the picture put you where the game does? | both | YES by the sums (ns.ShoulderSpotAt, ns.ShoulderTilt) | shoulderpage.lua |
| Q3 | Is your character drawn in the picture, from behind, against its place? | forever | YES, from behind, in its place, Follow HUD round it; feet in the air over the monastery's ground at every height; the Twin Peaks hillside, seen in game, turned down by the user (2026-12-25: "something from forever"): the user then picked 241 Raid (LoadScreenRaid, on both clients, read from their storage), and only a few buffs and debuffs with the Cooldown Manager in the picture, the other frames while pointed at (shoulderpage.lua pins it); not seen in game yet | runs 1 and 2 page |
| Q4 | Do all the rows open with their controls clear, inside the window? | forever | YES, all seven | run 1 page |
| Q5 | Dragged: saved, and the game's tilt and side follow at once? | forever | YES: -100% to -15%, left 40%, pad 0.85 to 0.535 at once, offset 1.40 to -2.79 | run 1 page |
| Q6 | Is the Calibrate grid still typed in and reset as before, in its new row? | forever | YES: typed, refused past 100%, emptied, Reset; the row's own shot was out of the window | run 1 forms |
| Q7 | Is the slider still written the same frame? | forever | YES both; its Vertical 50% check was the test's fault (a slider under 0 counts from its left end) | run 1 lag |
| Q8 | Retail in game | retail | not run (not asked for) | |

## Plan tree
Q3 no: the portrait in the model's place (as before), nothing else changes. Q4 no: a layout fix, proven in the Menu Lab. Q5 no: read the log's pad and offset lines, no second probe needed.
Not covered by run 1: the real mouse on the drag (the test calls the same Grab and DragTo), Follow HUD's frames in the world (its code is unchanged; followtest has it).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | q5a1f: shoulderpage setup lag page turning forms | 30 pass, 3 fail, all three the test's: Q4 Q5 Q6 Q7, half of Q3 | Q3 at the default height: popups the test before left open covered the picture. The kit closes ours now |
| 2 | 2026-12-25 | q7515: shoulderpage setup lag page forms | 28 pass, 2 fail, both the test's: its control saved a setting without applying it while our loop slept. Q3 Q6 answered, Vertical 50% and 0% the same frame; Horizontal's same frame is run 1's | nothing open but the picture's look (the user's call) |
