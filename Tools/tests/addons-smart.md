# Addons page, sure finds, better guesses, updates: test ledger
Goal: a scan's finds are sorted, their row guesses are right more often, and an addon's update that changed its frames is noticed.
Code: FrameGuess.lua, UI/AddonsPage.lua, Core.lua (addonLooks), Profiles/Profiles.lua. Tests: /cine debug addonsmart
(Dev/SupportLabTest.lua), Tools/offline/addonsmart.lua (60 checks, both clients).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | What does the look for updates cost over every real frame, its worst slice? | forever | 142 ms over 76 slices, worst 8.9 ms | run 1 look |
| Q2 | Does a first look stay silent with the player's real addons? | forever | YES (HealKit; two addons loaded) | run 1 look |
| Q3 | Do real frames sort Ready / Not sure / folded, and does Add all take only Ready? | forever | YES, Add all took the two Ready ones only | run 1, run 2 sort |
| Q4 | Does the row button's menu open and fit, do the cards' words end before the buttons? | forever | opens, the cards fit; the menu itself is not in the shot (closed by then) | run 2 sort, shots |
| Q5 | After a version change: one new and two gone, on the list and the page? | forever | YES, both shots opened and clean | run 1 update |
| Q7 | How much of a 27 ms redraw of HealKit's page is the new parts? | forever | under 1 ms (ScanOf 0.98, the rest 0.01 or less) of 11 ms | run 2 sort |
| Q6 | What does Support Lab make of real addons now (old recordings are gone from the save)? | forever | recorded for 9 supported addons and FreeGridBars; most misses are frames not made on a level 7 with the addons not set up | q3475 |

## Plan tree
Q1 worst slice over 12 ms -> fewer frames a slice, same look. Q2 no -> the lines name the addon and kinds: widen what counts as
seen before. Q3 no -> the clue lines say which rule. Q4 no -> narrower words. Q6 feeds the next round of guesses, no code now.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q9b20) | 2026-12-29 | addonsmart | Q1, Q2, Q5: 18 pass, 1 fail, errors +0 | Q3, Q4: the test's fault, BoatTimers is "new" to Support Lab, whose dev-only page has no found cards; run 2 opens the players' page |
| 1b (q3475) | 2026-12-29 | supportlab rebuild learn | Q6: 13 pass, 0 fail, errors +0 | addons set up and in use: no run yet |
| 2 (qef32) | 2026-12-29 | addonsmart sort | Q3, Q4, Q7: 12 pass, 1 fail, errors +0; three shots opened, clean | the fail is the test's: a heading's text box is page wide, its word is not (fixed) |
