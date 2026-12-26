# Card Vision's one page: test ledger
Goal: every card's settings on one page, look C, a card's change offered to its whole type or group.
Code: Visions/CardsPage.lua, Visions/CardOptions.lua, UI/CardKit.lua, Migrations.lua (cardPageV1). Plan: Tools/card-vision-one-page-plan.md.
Test: `/cine debug cardpage` (Dev/CardVisionPageTest.lua), rehearsed offline by Tools/offline/cardpagekit.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Every control changes its setting, Reset puts all back | both | YES | offline cardpage.lua |
| Q2 | Old saves, profiles, backups, shared codes look the same after the update | both | YES | offline cardpagekeep.lua |
| Q3 | Every view and every card's page in real letters: nothing over or cut | both | YES, shots read | qa26d views, cards |
| Q4 | A look pointed at saves nothing, a click does; All <look> cards; Reset | both | YES | qa26d change |
| Q5 | Revived in the top bar: words in the picture | both | NO: a letterbox bar is 5 tall there, words unreadable; letterbox off (retail), drawn in the lower third. Fixed: the picture's own bars, 30 tall, always up Forever YES, 15 tall, shots read | q8b2f, q7071 (letterbox off) |
| Q6 | What a view costs in ms | both | YES: a card 6 ms, its looks 15 ms, laid out again 1 ms | qa26d cost |
| Q7 | A real mouse drags the words to another spot | both | YES: it goes where it's let go (Forever: let go at 260, 203, over the bottom bar, and it's in the bottom bar) | qa26d retail, qe19e Forever |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qa26d) | 2026-12-26 | cardpage, both | Q3, Q4, Q6, Q7 on retail | Q5: the check only asked if the words were inside the picture, now also in the bar and 11 tall; Q7 on Forever: the drop's place wasn't logged |
| 2 (q8b2f) | 2026-12-26 | cardpage views revived drag, forever | Q5 on Forever | Q7: the mouse never moved (one tooltip from the first shot to the last), no drag was made; now 3 minutes, then a skip |
| 4 (qe19e) | 2026-12-26 | cardpage drag, forever | Q7 | its FAIL was the test's: it wanted the lower third whatever box the drag ended on; now it compares with the box it was let go over |
| 3 (q7071) | 2026-12-26 | cardpage views revived, retail | Q5 on retail, 6 of 6, shots read | nothing left open |

## Reevaluation before run 4
- Broke: I took it that a player would be at the mouse when the drag came. In run 1 the log couldn't say where the drag was let go; in run 2 the mouse never moved for the whole run, so the step timed out after 60 s and read as a fail.
- Unknown: does a real mouse drag in the picture land where it's let go on Forever (retail: yes, run 1)? Is a top bar card in the bar and readable on retail with the letterbox off (run 3, still queued)?
- Covers: step drag answers the first: it waits 3 minutes, logs the place it was let go and the spot, and skips if nobody drags. Run 3 answers the second. Nothing else is open.
