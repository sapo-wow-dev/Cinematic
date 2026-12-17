# EllesmereUI bag bar / micro menu end caps: test ledger
Goal: with CineMode fading the bag bar, EllesmereUI's end caps (gryphons) on it go too (bug B83).
Code: Support/EllesmereUI.lua:294 (FollowOwnAlpha BagsBar, MicroMenuContainer), Frames.lua fade; Dev/EuiBarCapsTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does EUI's bag bar cap frame stay up when our fade writes BagsBar's alpha? | forever | YES, stays at 1 (run q34bc) | code read: EUI copies alpha only via ns.AB_FadeTwin from its own fader |
| Q2 | Same for the micro menu caps (MicroMenuContainer)? | forever | YES, stays at 1 (run q34bc) | same code |

## Plan tree
Q1 stays up -> fix: set ns._abFadeTwin[frame] alpha from our fade (EUI's ns is private: look for a public hook, else hook BagsBar SetAlpha and copy onto the cap frame); then need: the cap frame's lookup from outside (child of EllesmereEAB_BagBar), logged by step 1.
Q1 goes with bar -> not this; ask the player which bar the cap belongs to (/cine log, End Caps choice).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 q236a | 2026-12-17 | euibarcaps | nothing | test bug: cap frames never built (my hand-run layout pass is stamp-gated on bar 1, EUI builds extra-bar caps in its login apply); EUI was also just enabled with no first-run setup |
| 2 q34bc | 2026-12-17 | euibarcaps | Q1 YES, Q2 YES: with the bars at 0 both cap frames stay at alpha 1, gryphon on screen (shots) | nothing; the fix is next |
| 3 q5d75 | 2026-12-17 | euibarcaps | fix confirmed: 7 of 7, caps 0 with the bar, 1 when it returns, both bars | nothing |
