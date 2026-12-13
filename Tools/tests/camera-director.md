# Camera director: test ledger (Camera/Director.lua, Camera/Camera.lua ns.DecideScene)

## Questions
| # | Question | Client | Answer | From |
| --- | --- | --- | --- | --- |
| Q1 | Nothing picked on the Cameras page, a camera started by hand that ends in a fight (the director asleep), then the fight ends: a camera with Wait for the Calm Timer started by hand a few seconds later waits only what's left of the Calm Timer from the fight's end, not a whole one? (Fix card Tools/audits/2026-12-09-director-fight-end.md) | both | Forever YES: asleep 2 s into a 26.6 s fight with it seen, its fight mark let go 0.21 s after the end; retail open | offline directorfightmatrix.lua; run q8589 (/cine debug calmend: Enable Cameras off 2 s in put it to sleep) |
| Q2 | The director resting till a known moment (standing still, Calm Timer, chat, walk/run wait, trigger wait), its C_Timer come before its time by GetTime (rule forever.c_timer.early-by-gettime): is the moment still decided? Before 2026-12-13 the timer was let go with no other asked | both | offline YES (before: 15 of 32 moments met, the rest never; now 32 of 32); Forever YES: 11 of 11 moments within 0.018 s, 1 of the director's timers 0.9 ms early among them; retail open | offline camerarestmatrix.lua step 25; run qa2da (/cine debug calmend 2) |
| Q3 | How early does a C_Timer callback come by GetTime, at most, and how often? | forever | 3 of 120 early, by 0.7 ms at most, the director's 1 by 0.9 ms, at 106 fps; a low frame rate not measured | run qa2da |
