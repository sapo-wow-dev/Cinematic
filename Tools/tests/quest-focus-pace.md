# Show just that quest's fade pace: test ledger
Goal: the other quests fade back at the fade's own pace, also while other frames fade
Code: Frames.lua (ns.UpdateFadingFrames, ns.QuestFocusTick), Dev/QuestFocusTest.lua step pace

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Why did the others stop after one step? | both | the passes in between moved only the other fading frames, never the focus; the whole pass then waited up to 5 s | offline Tools/offline/questfocuspace.lua (failed before the fix, passes after), run q1690 |
| Q2 | In game, do the others come back within the fade's time with frames fading beside them? | forever | yes: 1.26 s of a 1.50 s fade, the passes in between running | run q1887 |

## Plan tree
Q2 yes -> done. Q2 no -> the step's alpha-by-seconds line says whether it stalled or is only slow.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qa2d6 | 2026-12-19 | questfocus pace | others back in 1.3 s, but by whole passes | Q2: the in-between steps never ran (every frame forced at once included ones that cannot go on alone); now only the action bars |
| q1887 | 2026-12-19 | questfocus pace | Q2 yes (PASS, 1.26 s) | none |
