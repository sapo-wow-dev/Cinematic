# Quality of Life, one page: test ledger
Goal: Quality of Life is a row on Cinematic > Settings with its own switch, and one page; the Keyboard Map and Wheels are views of it; what ran before the update runs after.
Code: UI/QolPage.lua, QoL/WheelsPage.lua, QoL/KeyboardMap.lua, UI/SettingsPage.lua, Migrations.lua (qolPageV1), Dev/QolPageTest.lua
Offline: Tools/offline/viewfirstopen.lua (each view's first open: its switches drawn as set), Tools/offline/qolswitch.lua (on, off, on, in a fight, a profile's pick: with no reload), Tools/offline/qolpage.lua (every setting has a control, each changes and goes back), qolpagematrix.lua (every save before and after), the Menu Lab

Only the game can show (the stand-in has no game menu bar, no frame attributes, no real key names):

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Do the pages look right with the game's art: words whole, nothing on anything? | forever | yes, 19 shots looked at | run 1 steps row, page, map, wheels |
| Q2 | Does the Menu Wheel's ring draw the game's own buttons (empty offline)? | forever | yes, 11 of 11 | run 1 step wheels |
| Q3 | Wheels off: is a wheel's key dead at once, and alive again as it's on? | forever | yes, both ways | run 1 step wheels |
| Q4 | Do the Reload button, "(N left)" and the drag strips follow their own switches at once? | forever | yes: Reload button, XP left, drag | run 1 step works |
| Q5 | Does "Open the map" open it from its new place? | forever | yes | run 1 step map |
| Q6 | A save of the user's own after the update: the old switch gone, helpers off where the page was off? | forever | yes: helpers kept, old switch gone; all wheels were off before too | run 1 step kept |
| Q7 | Turned on by its row with no reload, left out at login: does all of it come up (the wheels' secure buttons, the Reload button), nothing blocked, no Reload box, how long does the click take? | forever | yes, all of it, nothing blocked, no box; 22 ms, once | run 2 step late |
| Q8 | Off and on again by its row: gone and back at once? | forever | yes, both ways | run 2 step row |
| Q9 | Its switches drawn as they're set on the page's very first open, by a click on its row (they were plain white: the user, 2026-12-28)? | forever | yes, 3 of 3 in sight | run 3 steps row, page |
| Q10 | With the Vision Wheel gone, every other wheel lists and draws, the Master Wheel leaves it out, no error or blocked line? | forever | yes: 4 on the ring, no error | run 4 step wheels |

## Plan tree
Q7 blocked or an error: which file's code, run later than login; its handler goes through ns.AtLogin. Over 100 ms: the files run over a few frames.
Q1 a word cut: its label or place. Q2 empty: BarButtons read before the bar is there, paint again on show. Q3 no: ApplyWheelSwitches'
gate. Q4 no: the row's "changed". Each fix is offline-checked first; one more run of that step alone.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-28 | q7b51 (/cine debug qolpage) | Q1-Q6, 54 pass, 0 errors | nothing on Forever; Retail not run in game. The named wheel read "My wheel" in its shot: the test set the box from code, typing is what saves; the test now names it as typed (checked offline) |
| 2 | 2026-12-28 | q1200 (/cine debug qolpage leave late row works wheels) | Q7, Q8, 38 pass, 0 errors | nothing on Forever; Retail and the first turn-on in a fight only offline |
| 3 | 2026-12-28 | qfc6f (/cine debug qolpage leave late row page) | Q9, 31 pass, 0 errors; the first turn-on 44 ms this time (22 in run 2) | nothing on Forever; Retail only offline. Runs 1 and 2 missed it: step page refreshed the page before looking |
| 4 | 2026-12-28 | q4c1c (/cine debug qolpage wheels) | Q10, 17 pass, 0 errors, all 6 shots looked at | nothing on Forever; Retail only offline |

## Reevaluation before run 4
- Broke: nothing in the earlier plan: runs 1 to 3 settled Q1 to Q9. This is a new request (the user, 2026-12-28: "get rid of vision wheel"), and it changes the wheels' shared code (MarkerWheel.lua), which those runs saw only with it in.
- Unknown: Q10: with the Vision Wheel gone, does the Wheels page list and draw every other wheel, does the Master Wheel's ring leave it out, and does the game load the secure wheels with no error or blocked line?
- Covers: all of it, step wheels alone. Old saves naming it are proved offline (qolpage.lua, upgrade-check.py); Retail only offline.
