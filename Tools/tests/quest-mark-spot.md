# Quest mark beside a name: test ledger
Goal: the quest mark sits left of a name shown alone, whatever the name's scale, on Forever and retail
Code: Plates/PlateParts.lua (QuestIconSpot, PlaceQuestIcon), Dev/QuestMarkSpotTest.lua, Tools/offline/questiconscale.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Name drawn at another scale than the bar? | forever | YES: text 0.64, bar 0.96 | run qc6bf |
| Q2 | Plate regions measurable (GetCenter/GetLeft)? | forever | NO, restricted | run qe3e9, qc6bf; rule forever.plate.region-restricted |
| Q3 | Mark anchored left of our name when nothing measures? | forever | YES | run q5782 |
| Q4 | Does it look right (shot)? | forever | YES: diamond right at the name's left, WoWScrnShot_122326_061119 | run q5782 |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q5ce0 | 2026-12-23 | questspot | nothing | kit had CineMode off: no name drawn (test bug) |
| qe3e9 | 2026-12-23 | questspot | Q2 | bar GetCenter errored, test read unguarded (test bug) |
| qc6bf | 2026-12-23 | questspot | Q1, Q2 | the fix had to anchor to the name; test only skipped (new question) |

## Reevaluation before run 4
- Broke: I assumed positions could be read on Forever plates; they can't, so the scale conversion never ran there.
- Unknown: whether the anchored mark lands left of our name (Q3) and looks right (Q4); retail still unchecked (not asked).
- Covers: the new step places a real mark via PlaceQuestIcon, checks its anchor/x state (Q3) and takes a shot (Q4). Retail not covered: Forever only.
| q5782 | 2026-12-23 | questspot | Q3, Q4 | nothing (retail not run) |
