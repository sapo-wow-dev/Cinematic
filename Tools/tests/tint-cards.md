# Tint pages' rounded cards: test ledger
Goal: the Time of day and Zones pages (commit e8e6cb5a) draw right in the real window.
Code: Style/TintStyle.lua; test: Dev/AtmosphereTest.lua steps 18 (holidaypage, now opens "Tint Zones") and 21 (tintcards)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Every text on both pages shown whole (Swamp and jungle not cut)? | forever | open | Menu Lab uses a web font, not the game's |
| Q2 | Phase cards and mood chips apart and inside the page? | forever | open | the stand-in has no layout |
| Q3 | Place and Look here pickers and the Strength sliders there, nothing over them? | forever | open | the Menu Lab draws no dropdowns or slider tracks |
| Q4 | A phase picked: editor shown, hint gone; again: back? A mood clicked and put back? | forever | open | offline stand-in runs no scripts |
| Q5 | How do the rounded cards, pills and chips look (shots)? | forever | open | art only the game draws |
| Q6 | Step 18 (Holiday moods) works on the new Tint Zones page? | forever | open | it looked for a Zones tab button that no longer shows |

## Plan tree
Every probe is a verdict in one run; the shots are opened after. A FAIL names the control; fix that and re-run only step 21. Retail not needed (user, 2026-12-18).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
