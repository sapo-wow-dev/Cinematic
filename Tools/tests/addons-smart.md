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
| Q8 | The row button's list with a search (ns.OpenPickList, 2027-01-02): does it open with the keys in the search, fit, narrow, pick, and go with the settings? What does a letter cost? | forever | YES to all; 0.14 to 0.2 ms a letter | runs 4 and 6 rowlist |

## Plan tree
Q1 worst slice over 12 ms -> fewer frames a slice, same look. Q2 no -> the lines name the addon and kinds: widen what counts as
seen before. Q3 no -> the clue lines say which rule. Q4 no -> narrower words. Q6 feeds the next round of guesses, no code now.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q9b20) | 2026-12-29 | addonsmart | Q1, Q2, Q5: 18 pass, 1 fail, errors +0 | Q3, Q4: the test's fault, BoatTimers is "new" to Support Lab, whose dev-only page has no found cards; run 2 opens the players' page |
| 1b (q3475) | 2026-12-29 | supportlab rebuild learn | Q6: 13 pass, 0 fail, errors +0 | addons set up and in use: no run yet |
| 2 (qef32) | 2026-12-29 | addonsmart sort | Q3, Q4, Q7: 12 pass, 1 fail, errors +0; three shots opened, clean | the fail is the test's: a heading's text box is page wide, its word is not (fixed) |
| 3 (qe683) | 2027-01-02 | addonsmart rowlist | part of Q8: opens in 4.9 ms, 111 rows, keys in the search, on screen, no name cut | the list was gone by the first shot and nothing said why; now it keeps what closed it (win.closedBy), the test opens it again after a click and fails on anything else (q9a24) |
| 4 (q9a24) | 2027-01-02 | addonsmart rowlist | Q8 but one: 17 pass, 1 fail, errors +0; the close in run 3 was a mouse press (GLOBAL_MOUSE_DOWN, by design); search, X, wheel, Enter, closing with the settings work; a letter typed 0.2 ms, 0.24 KB; five shots opened, clean | opened again the pick wasn't lit: the emptied search's OnTextChanged comes a frame late and put the light on top. Fixed (same words: no new look), offline check added; run 5 confirms |
| 5 (qcb59) | 2027-01-02 | addonsmart rowlist | nothing: 2 pass, 1 fail, gone 0.3 s after the open | the test's fault: its first check didn't log why the list closed; now the test ignores the mouse and every check says why (run 6) |

## Reevaluation before run 4
(The row list's own runs: qe683, q9a24, qcb59, then this one.)
- Broke: that nobody clicks in a hands-off run. A press off the list closes it, by design, and the player steers the camera with the mouse. Run qe683 and qcb59 ended on it without saying so (q9a24 logged GLOBAL_MOUSE_DOWN; the other two are likely the same, not proven).
- Unknown: does the picked row come up lit and in view when the list is opened again (fixed after q9a24, offline check added)? Does anything but a press close the list by itself?
- Covers: both. The test takes the list off GLOBAL_MOUSE_DOWN at every open, so a press can't end it; any other close is a FAIL with its reason (StillUp, at the open and around each shot). "opened again: Minimap is lit" answers the first. Closing on a press is proven by q9a24 and by Tools/offline/addonsmart.lua.

Run 6 (qa3a0, 2027-01-02, Forever): 18 pass, 0 fail, errors +0, five shots opened and clean. The picked row comes up lit and in view; with the mouse left out nothing closed the list by itself. First open 2.9 ms, a letter typed 0.14 ms and 0.35 KB. Q8 closed; retail not run.
