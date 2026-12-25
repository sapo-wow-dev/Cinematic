# Minimap Hide "Zone bar" leaves the bar's art in CineMode: test ledger
Goal: with Zone bar ticked, the zone's name and its bar are both gone, in CineMode too; the clock stays as it was
Code: Style/MinimapStyle.lua (DressZoneBar, HideAgain); why: Frames.lua AddHeaderArt, ns.DetachWhileFading

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Why does the art stay? | forever | only the button was set to alpha 0, and its art ignores that alpha while CineMode fades anything (offline: art at 1.00, ignoring true, 3 checks failed on the old code) | Tools/offline/headersquare.lua |
| Q2 | Ticked in CineMode with the header row kept: art and name gone, clock as it was? | forever | open | run 1 |
| Q3 | Unticked: bar and name back? | forever | open | run 1 |

## Plan tree
Q2 yes, Q3 yes: done. Q2 no: the log line says the art's alpha and whether it ignores its button. Q3 no: the alpha HideAgain kept is wrong.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | minimapsquare zonecine (q91c0, forever) | Q2 yes: art 1 -> 0 while ignoring its button, name 0, clock 1; Q3 yes: both back at 1. 5 PASS, errors +0 | none |
