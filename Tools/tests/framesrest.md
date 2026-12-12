# Frames rest with every row Always: test ledger
Goal: a player with every HUD row on Always doesn't pay for the frames' pass, and sees nothing different
Code: Frames.lua (NOW_AND_THEN, ns.FramesPassWanted, entry.snapTo); card Tools/audits/2026-12-12-frames-rest-now-and-then.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | OnShow / OnHide run inside Show / Hide, on visible changes? | forever | YES | rule all.frame.onshow-children-first |
| Q2 | Which frames keep the pass awake with every row Always? | both | the figure's rule, PossessActionBar, Forever's QuestTimerFrame, retail's QueueStatusButton | Tools/sim bench with recorded frames, 2026-12-12 |
| Q3 | Does the pass rest in the real game with every row Always? | forever | YES, 0.2 s after the last row went Always | run 1 (q102d) step 1 |
| Q4 | Woken by a frame's OnShow, with no flash in CineMode? | forever | YES, alpha 0.00 in all 80 frames read from the Show | run 1 step 2 |
| Q5 | Rests again as it hides? | forever | YES, within 0.2 s | run 1 step 3 |
| Q6 | The hook on PossessActionBar in a fight: a blocked action? | both | open; needs a possess spell, the hook only marks a flag and wakes the tick | not in a run |

## Plan tree (step 3)
Q3 no -> step 1 logs every row, state and managed frame that could hold it: fix from that. Q4 no -> the alphas say whether it's one drawn frame (the tick's order) or a fade.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-12 | framesrest | Q3 Q4 Q5 (4 pass, 0 errors, Forever 71346) | Q6: no possess spell in a run |
