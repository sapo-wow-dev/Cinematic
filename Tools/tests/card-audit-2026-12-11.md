# Card Vision audit 2026-12-11: test ledger
Goal: the five fixes of the 2026-12-11 Card Vision audit (when our cards take over the game's lines) hold in game.
Code: Visions/CardMoments.lua, Visions/ZoneCard.lua, Visions/Cards.lua; test Dev/ZoneCardTest.lua steps 12-16 (offline: Tools/offline/zonecardaudit.lua)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A "Discovered:" line for a place kept "shown" (d43364fb): no card, the game's line goes; kept with no card (true): line stays? | forever | YES: had line gone, kept line stays (4 PASS) | run 1 (q0267) |
| Q2 | A line written just before a Discovered card stays on the game's line frame (d4b48bc4)? | forever | YES: the earlier line still up at 0.4 s (PASS; q0267's shot came after both faded, the shot moved to 0.4 s) | run 1 (q0267) |
| Q3 | A Zone card waiting on a line for a place had before plays as the line comes, under 2 s, not at 5 s (91fc773d)? | forever | YES: Zone card at 0.3 s, line gone, zone name hidden | run 1 (q0267) |
| Q4 | A Discovered card waiting behind a bigger card leaves the game's line, kept true, then plays (8f596afe, finding 2)? | forever | YES: waits behind Level up's card, the game's line stays, kept true, plays after (4 PASS) | run 1 (q0267) |
| Q5 | The Zone card's Show in row says no here / Cinematic stopped: the game's zone name shows, no card (ce279fe3, finding 4)? | forever | YES: the game's name at alpha 1, no card, refused (both Discovered on and off) and stopped (7 PASS) | run 1 (q0267) |
| Q6 | Held through a fight (finding 2, the user's pick A): line hidden now, card after | both | offline only: discoverwaitmatrix (needs a fight; not worth a fight run) | - |
| Q7 | Letterbox-bar look with Don't show, no letterbox (finding 4) | both | offline only: zonerefusedmatrix (same Refusal path as Q5) | - |

## Plan tree
All PASS -> done, report. A FAIL in one step -> read its card lines in the main log (category card), fix that fix alone, rerun only that step. Step 15 SKIP (Level up's card in another spot) -> the waiting state is offline-proven only; say so.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-11 | /cine debug zonecard 12 13 14 15 16 (q0267, Forever) | Q1-Q5: 20 PASS, 0 fail, 0 errors; 6 shots checked | Q6, Q7 offline only (a fight; the letterbox look shares Q5's path). Step 13's shot moved earlier (test only) |
