# Show just that quest's fade pace: test ledger
Goal: the other quests fade back at the fade's own pace, also while other frames fade
Code: Frames.lua (ns.UpdateFadingFrames, ns.QuestFocusTick), Dev/QuestFocusTest.lua step pace

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Why did the others stop after one step? | both | the passes in between moved only the other fading frames, never the focus; the whole pass then waited up to 5 s | offline Tools/offline/questfocuspace.lua (failed before the fix, passes after), run q1690 |
| Q2 | In game, do the others come back within the fade's time with frames fading beside them? | forever | yes: 1.26 s of a 1.50 s fade, the passes in between running | run q1887 |
| Q3 | With nothing else fading, are the others back in the fade's time? | retail | offline: no before (3.43 s of 1.50, the pass read ns.questFocusFading before its loop set it), yes after the fix 2026-12-26; in game yes, 1.23 s with 0 other frames fading | questfocuspace.lua, questfocuspacematrix.lua; run qfbbb |
| Q4 | Q2 on retail? | retail | yes: 1.21 s of 1.50, 18 other frames fading at most | run q303f |

## Plan tree
Q2 yes -> done. Q2 no -> the step's alpha-by-seconds line says whether it stalled or is only slow.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qa2d6 | 2026-12-19 | questfocus pace | others back in 1.3 s, but by whole passes | Q2: the in-between steps never ran (every frame forced at once included ones that cannot go on alone); now only the action bars |
| q1887 | 2026-12-19 | questfocus pace | Q2 yes (PASS, 1.26 s) | none |
| q303f | 2026-12-26 | questfocus pace alone, retail | Q4 yes (PASS, 1.21 s) | Q3: alone skipped, a test bug: the reveal of step pace (30 s) still held the tracker up. Each step ends it now |
| qfbbb | 2026-12-26 | questfocus alone, retail | Q3 yes (PASS, 1.23 s, 0 others fading, steps in between ran) | none |

## Reevaluation before run 4
- Broke: nothing in this feature's plan. The session's runs 1-3 were another question (dungeon-tracker.md, the boss list left faded: closed by q28b0). Run 2 was wasted: a step queued alone that needed step 1. Both steps here set themselves up, neither needs the other.
- Unknown: Q3, are the others back in the fade's time in the real game with nothing else fading? Q2 on retail, the same beside the bars (only run on Forever)? Does the real game reach "nothing else fading" at all, or is some other frame always fading?
- Covers: all three. Step alone answers Q3 and logs the most other frames fading at once (0: the case was reached); step pace answers Q2 on retail. Not covered: Forever in game (same code, offline on both).
