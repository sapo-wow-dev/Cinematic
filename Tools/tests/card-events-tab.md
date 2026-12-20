# Card Vision Events tab (rebuilt 2026-11-23)

Test: `/cine debug cardevents` (Dev/CardEventsTest.lua). Mockups: Option B with tabs, picked by the user.

| run | client | result | notes |
| --- | --- | --- | --- |
| 1 | forever | 19/19 | tiles, picks, tabs, tab off, find, page off all pass; shots never showed the tab row (below the window): test now scrolls to it |
| queue qcb80 | forever | 23/23 | compact layout: preview 300x150, type settings beside it (x 1538 vs preview right 1522), tabs and first 4 rows on the first screen |

Open: retail not run yet. Offline sweep: the known Card Vision stack overflow (stand-in sizes never settle) now reports from wow.lua; added to both baselines.

| question | status | how |
| --- | --- | --- |
| A bar type picked (Top bar, Danger): the panel shows Letterbox scale, then Size, then Font, each row clear of the next, and Size changes the type's cards with no letterbox up (fix card Tools/audits/2026-12-11-card-panel-size.md; offline: cardpanelmatrix.lua, the stand-in keeps no points) | Forever YES: the Top bar group and Danger each show Letterbox scale, then Size, then Font (tops 680/650/616 and 658/628/594), every part clear and in view, the 3 shots match; retail open | run q234a (cardevents 3, 14/14, no errors) |
| A top bar card too wide for either side of a Mac's camera notch: smaller, clear of it, still readable, with the game's own font widths (fix card Tools/audits/2026-12-12-notch-long-cards.md; offline: notchfitmatrix.lua) | Forever YES: clear of it, on the screen and readable in all 6 cards, shots match; 55 letters fit full size at a 5% letterbox, 43 of 59.5 at 8%; 160 letters at 5%: 16 of 37.2. Its 3 FAILs were the test's guess of the sizes, now worked out from the widths (replayed: notchfitwant.lua). Run 2: 21/21, 240 letters stay full size, under the notch and off both sides. Not seen: a real Mac; retail | queue q0b3c, qee95, 2026-12-12 |
| A Mac with a camera notch: after a UI scale change, two top center cards up re-lay beside the notch at the new size, not under it (fix card Tools/audits/2026-12-11-notch-row-fallback.md; offline: cardrows.lua 12e2, no real notch) | open: needs a Mac with a camera notch (none run here, 2026-12-11; whether the user has one not known) | a Mac player's /cine log notch: line after a UI scale change, or the user's Mac |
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

## Spot groups, panel and one list (the mockup, 2026-12-11)

| run | client | result | notes |
| --- | --- | --- | --- |
| q3370 | forever | 0/3 | login error from another session's half-saved Options.lua: no page built |
| q4dcc | forever | 17/17 | spot groups worked; shots: tabs jumped 27 between a spot and a type, Font dropdown cut at 160 |
| q88cf | forever | 11/11 | fixed both; the user then: "this doesnt really look like your mock up" |

## Reevaluation before run 4 (spot groups)

Broke: the plan, not the runs. All three runs passed what they checked, but they checked my build against my own description, never against the mockup. The user saw a narrow settings column beside a preview and the six situation tabs kept, where the mockup had a full-width panel and one list. Rebuilt to the mockup ("Drop the preview"; the situation switches dropped, cards of a switched-off tab unticked by Migrations.lua).
Unknown: do the groups sit in the mockup's rows in the game's fonts (offline: 590 of 600)? Does the panel's header, chips and slider row lay out clear in game? Does the list hold only the scope's cards, each row's situation clear of its chips? Does Show which cut the list to Kill streak? Does a row of another type, flashed or found by /cine find, pick its type?
Covers: layout (rows, tiles in groups, panel as wide as the groups, list under it, overlaps), pick (each type: panel words and list rows; row situations clear of chips), spots (top bar chips, count, list, Mixed to 70%, screen center Size, back to Danger, part overlaps), which (own count, Show which and Show all, the Own: chip), find (flash and /cine find pick its type). Shots of each are checked against the mockup this time.
| q7d6c | forever | 25/26 | layout, pick, spots, find all pass; 8 shots match the mockup. FAIL: Kill streak's row chip read "Ticker" alone: the test set its own Letterbox scale with the page open and never refreshed the rows (a player sets it on the Card Style tab; coming back refreshes). Test now calls the kit's Refresh first |
| q3240 | forever | 5/5 | which step: Kill streak's row chip "Own: Letterbox scale" once the kit's Refresh reads the rows again |
| q04e3 | forever | 1/1 | arrowhover: the type arrow's hover is its own texture added (the game's round glow showed a blue box under it); shot: the arrow brighter, no box |

## Reevaluation before run 7

Broke: nothing in the page's working; runs 5 and 6 each settled one small thing the user saw (a stale test read, the arrow's hover box), and run 7 is the user's look change: the panel's brown fill and gold edge ("i dont like this background color") now no fill and a thin grey edge.
Unknown: does the panel read well with no fill on the game's window, its parts still clear and the list under it?
Covers: layout step (no BACKGROUND texture on the panel, the panel's place, overlaps) and its shot, read against the user's screenshot.
| qff0e | forever | 7/7 | layout: the panel no fill, a thin grey edge (the user: "i dont like this background color"); shot matches |

## Reevaluation before run 8

Broke: nothing; run 8 is the user's new ask: an All card types pick with Font alone ("if anything just to change font").
Unknown: the All group placed clear after Banner, the panel Font-only and clear, one font reaching all 10 types in game.
Covers: the all step (group in view and clear, every tile lit, the list every card, Font alone, one font written to all 10, back to one type) and its shot. Offline cardspots.lua proved the scope, chips and header on both clients.
| q14e2 | forever | 7/7 | all: All card types after Banner, every tile lit, 35 rows, Font alone, one font set on all 10 types, a tile after: one type, Size back; shot matches |
| q234a | forever | 14/14 | spots: a bar type's panel (Top bar group, Danger): Letterbox scale, then Size, then Font, in order (new PanelOrder check) and clear; Danger now checked for Size too. Step marked proven |

## Error card with no letterbox (2026-12-20)

| question | status | how |
| --- | --- | --- |
| Q-nobar1: CineMode, letterbox off, No letterbox "Same spot, no bar": the words alone at the top, where they sit in the bar, no bar drawn, the red line gone; out of CineMode the red line stays | Forever YES: words at the top with no bar, same spot as in the bar, red line kept outside CineMode; the one FAIL was the test reading a real game error that replaced its own (card log 08:31:12.44), check fixed since | run q49c3 (errornobar, 6/1, no errors) |
