# FlareUI health bar click button: test ledger
Goal: FlareUI's click button over its health bar follows Cinematic's fades and works in fights.
Code: Support/FlareUI.lua, Dev/FlareUIHealthClickTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Button hidden with the bar faded in CineMode? | forever | YES | qec89, qabf8, qa8fc step 2 |
| Q2 | Button there and over the bar in a fight that shows the bar? | forever | YES | q0fb3 step 3 |
| Q3 | A right-click reaches it, and the mouse on it counts as hovering? | forever | open (no press landed on the bar; offline only) | |
| Q4 | Button gone again after the fight? | forever | YES | qabf8, qa8fc step 4 |
| Q5 | Bar not shown in fights (your row unticked): button stays off? | forever | YES | qa8fc step 3 (button hidden all fight) |

## Runs
| Run | Id | Answered | Still open, and why |
|-----|----|----------|---------------------|
| 1 | qec89 | Q1 | cut off: Gamepad UI on; the test had no gamepad gate |
| 2 | qabf8 | Q4 | stuck in the fight: the step logged nothing |
| 3 | qa8fc | Q5 | the tester's row does not show in fights and the test didn't set it |
| 4 | q0fb3 | Q2 | the two right-clicks were not over the bar. Also: Wait at pull held the bar (alpha 0) at 1 s with the button shown |

## Reevaluation before run 4
- Broke: the plan assumed the health bar shows in fights; the tester's "Personal health bar" combat row is unticked (qa8fc: "combat row false", bar alpha 0 all fight). The test now ticks it for the run and puts it back.
- Unknown: Q2 and Q3. Nothing else: Q1, Q4 and Q5 are answered.
- Covers: step 3 samples the button and its place all fight (Q2), with or without a click; a right-click on the bar gives Q3. The menu itself is a screenshot.
