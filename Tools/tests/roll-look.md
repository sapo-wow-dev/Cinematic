# Roll Vision's Classic card: test ledger
Goal: the roll cards in Emote Vision's Classic look, with the game's loot roll art
Code: Visions/RollWindow.lua, Style/RollStyle.lua, Dev/RollLookTest.lua; offline Tools/offline/rolllooks.lua; plan Tools/roll-vision-art-plan.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Do the lootroll-* and loottoast-itemborder-* atlases exist? | forever | YES, all nine | run 1 (q8a60) |
| Q2 | Do the parchment, rim and tray draw under the card's words, not over them? | forever | YES | runs 1 and 2 shots |
| Q3 | Does the cast bar sit clear of the words and rows, at text 100% and 140%? | forever | YES, text 100% and 140% (small card gaps 5 / 7) | run 3 (q2706) |
| Q4 | Is the Plain card as it was? | forever | YES | run 2 (q336e) |
| Q5 | Retail | retail | not run | |
| Q6 | Ticking Classic / Plain on the Style tab: preview and cards change, no error? | forever | YES, preview follows each tick, no errors (fixed 2026-12-21) | run 4 (q40c4); found by the user's log 11:01 |

| Q7 | Does the popup-style card draw right in game, under a popup and after it? | forever | YES, under a stand-in popup (277x67, not the game's own: that needs a real drop); gap 3, both text sizes, Plain unchanged | run 9 (qb2b4) |

## Reevaluation before run 4
- Broke: that setting rollLook and calling RefreshRollStyle (the test, the offline check) is what a player does. Ticking the box draws the preview first.
- Unknown: only Q6 (Q1-Q4 settled; Q5 Retail not asked for).
- Covers: step "switch" ticks the real boxes three times and reads the preview's cards; errors counted by the kit. Retail: not covered.

## Plan tree
An atlas missing -> the card falls back to Plain: take that atlas's name from the log. Drawn over the words -> the art child's frame level. Overlaps -> the offsets (CLASSIC_X, the track's top, the rows' top).

## Runs
| Run | Date | Command | Answered | Still open, and why |
|-----|------|---------|----------|---------------------|
| 1 (q8a60) | 2026-12-21 | rolllook | Q1; Q2 and Q3 in the previews | Q3 live, Q4: no card came up, the test didn't set outsideCineRoll with CineMode off (fixed; offline 0 cards without it, 3 with) |
| 2 (q336e) | 2026-12-21 | rolllook | Q2, Q4, the bar of Q3 | the 140% tray fix, to confirm; its border FAILs were the test asking before your pick |
| 3 (q2706) | 2026-12-21 | rolllook | Q3; 12 pass, 0 fail, no errors | Q5 Retail: not asked for |
| 4 (q40c4) | 2026-12-21 | rolllook (switch only) | Q6; 3 pass, 0 fail, no errors | Q5 Retail: not asked for |

## Reevaluation before run 7
- Broke: the mock copied today's card once, then the card moved on during the shot's 1.5 s settle (run 6: no winner, no roll, "Rolling"); the small card's red status style was never put back.
- Unknown: only how the proposed card looks in the three states, for the user to judge. No game fact is open.
- Covers: the one "mock" step shoots all three states; the mock now follows today's card until each screenshot. It can't judge the look: that's the user's call.
| 5-8 (qf109, q928c, q2766, q88e4) | 2026-12-21 | rollmock | design mocks, for the user to judge; B picked | run 5 wasted (setup) |
| 9 (qb2b4) | 2026-12-21 | rolllook | Q7; 18 pass, 0 fail, no errors, 14 shots opened | a real drop beside the game's own popup; Q5 Retail |
