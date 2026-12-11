# Card Vision Events tab (rebuilt 2026-11-23)

Test: `/cine debug cardevents` (Dev/CardEventsTest.lua). Mockups: Option B with tabs, picked by the user.

| run | client | result | notes |
| --- | --- | --- | --- |
| 1 | forever | 19/19 | tiles, picks, tabs, tab off, find, page off all pass; shots never showed the tab row (below the window): test now scrolls to it |
| queue qcb80 | forever | 23/23 | compact layout: preview 300x150, type settings beside it (x 1538 vs preview right 1522), tabs and first 4 rows on the first screen |

Open: retail not run yet. Offline sweep: the known Card Vision stack overflow (stand-in sizes never settle) now reports from wow.lua; added to both baselines.

| question | status | how |
| --- | --- | --- |
| Error messages card with Hide error messages ticked for now's state: the game's red line stays hidden and no card shows (fix card Tools/audits/2026-12-09-error-card-hidden.md; offline: errorcardmatrix.lua) | Forever YES: Out of combat box ticked, our hide on (the game's error frame at alpha 0), the red line written, no card; retail open | run qc115 (cardevents 8, 8/8; qfe27, q2a2a, q6591 had Visions or Quality of Life left out) |

## Card rows (side by side in the letterbox bars, 2026-12-10)

| run | client | result | notes |
| --- | --- | --- | --- |
| qa6a2 | forever | 20/5 | rows measured cards off the screen in the frame they were set (stale: long name read 56 wide); errorcine's checks still assumed one card per place; shot taken after the cards had gone |
| q8312 | forever | 23/2 | widths summed from the words (matched the game's boxes exactly); cards already up never slid (slide sat inside the lower third's chat check) |
| q9f75 | forever | 12/1 | slide fixed: combat moved -69, apart from the error, Sleeping bag + Rested apart; "long name" fit on the user's 2867-wide screen (the row was right: log says fits, 692-2175 + 1361-1506) |
| qd9bf | forever | 13/13 | Combat and Out of range. side by side in the shot; combat back to the middle after the error; a name wider than the screen left the error to the game; Sleeping bag 1/3 + Trade District Rested side by side |

## Reevaluation before run 4

Broke: qa6a2 a real bug (stale screen reads) and test assumptions; q8312 a real bug (slide never ran) the offline check didn't see because it checked the target, not the move (now checks cue.shiftNow); q9f75 a test bug: the "too long" name was sized for a 1920 screen, not the user's ultrawide (2867 UI units), and the Entering combat card (user's hold under 1 s) was gone by the shot.
Unknown: none about the rows; the shot timing on the user's hold settings (fixed by a test card with holdExtra 4).
Covers: combat + error side by side and apart, centered, the first on the left, slide back after; a newer error and combat together; another addon's title; no room (a name wider than the screen, whatever its size); Sleeping bag line + Rested side by side and back.
