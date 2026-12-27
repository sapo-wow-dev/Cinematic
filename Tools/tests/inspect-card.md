# Inspect's card: test ledger
Goal: /cine why pick's card in the Why window's look, as the mock Tools/inspect-card-mock.src.html, with Always show.
Code: UI/Why.lua (MakeCard, Refresh, ReasonLine), UI/WhyList.lua (ns.WhyAlways, ns.whyDraw), UI/WhyPanel.lua (ns.WhyRowParent). Test: Dev/WhyTest.lua `inspectcard`.
Offline: `python -I Tools/offline/many.py --clients inspectcard inspectcardkit whyunits whyunitskit whylinkskit`; drawn: `build.py forever --only=game` (inspect-*).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | The right reason first, every link, "N more", the switch on every row and back? | both | yes | offline inspectcard |
| Q2 | The links still land on the frame's own row? | both | yes | offline whylinksmatrix |
| Q3 | Real layout: no text cut, nothing over another, all inside the card? | forever | yes; one gap under the title found in the shots, fixed after, checked offline only | run 1 |
| Q4 | Always show really brings a hidden frame up, and off puts it back? | forever | yes (Action bar 5) | run 1 |
| Q5 | The "..." list is over the card, not under it? | forever | yes | run 1, the shot |
| Q6 | Retail | retail | offline only | not run (Forever first) |

## Plan tree
Q3 no -> move the piece the log names, same step again. Q4 no -> ask the frames pass for a tick on the click. Q5 no -> the list on a strata of its own.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-27 | inspectcard (q557d) | Q3 Q4 Q5: 19 pass, 0 fail, 0 errors, 10 shots read | The gap fix isn't seen in game: found in this run's shots. Tidy now measures it |
