# Range Vision's Distance, a color for each range: test ledger
Goal: the distance text turns the color of the closest range your target is inside (Papyrus: blue out of range, yellow at 20 yd, red in
melee), set up in a Distance group of its own on Under you, Nameplate and Target frame (Tools/range-distance-colors-plan.md).
Code: Visions/RangeDistance.lua, RangeMarks.lua (Color), RangePage.lua (groups), RangeStage.lua, RangeHint.lua, RangeYards.lua.
Test: Dev/RangeHintTest.lua, steps rangegroup, rangecolors. Offline: Tools/offline/rangedistance.lua, rangedistancepage.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| D0 | Can the game say 5, 20 and 30 yd for your target, in a fight too? | both | YES, plain | rules forever.range.items-on-target, retail.range.items-on-target |
| D1 | The group as the approved mock on each place: the line, its dropdown, slider and dots, nothing covered | forever | YES; the colored bar's round ends were 2 px short of it (the disc's clear margin), fixed after the run, seen in the Menu Lab only | q6e58 |
| D2 | The color turns as each range is crossed, on all three places | forever | YES: blue, white, yellow, red in order, 173 of 173 reads right on each place | q6e58 |
| D3 | The same in a fight, with CineMode on, no error or blocked line | forever | YES: 56 reads in the fight, 0 errors, 0 blocked | q6e58 |
| D4 | D1-D3 | retail | open | the same steps, when asked for |

## Plan tree
- D1 something covered: that control's place alone, then rangegroup again.
- D2 a place has no text up: the log's "no text up" count says which; the target frame's box is made out of a fight only (BoxOf).
- D2 a wrong color: the log has the color and the one it should be, five a place.
- D3 wrong only in the fight: the watch's pace (RangeMarksTick) is the lead.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2027-01-02 | q6e58 Forever, a druid 46, rangegroup and rangecolors (33 pass, 0 errors), its six shots opened | D1, D2, D3 | D4: Retail, offline only |
