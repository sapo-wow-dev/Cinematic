# Camera director: test ledger (Camera/Director.lua, Camera/Camera.lua ns.DecideScene)

## Questions
| # | Question | Client | Answer | From |
| --- | --- | --- | --- | --- |
| Q1 | Nothing picked on the Cameras page, a camera started by hand that ends in a fight (the director asleep), then the fight ends: a camera with Wait for the Calm Timer started by hand a few seconds later waits only what's left of the Calm Timer from the fight's end, not a whole one? (Fix card Tools/audits/2026-12-09-director-fight-end.md) | both | Forever YES: asleep 2 s into a 26.6 s fight with it seen, its fight mark let go 0.21 s after the end; retail open | offline directorfightmatrix.lua; run q8589 (/cine debug calmend: Enable Cameras off 2 s in put it to sleep) |
