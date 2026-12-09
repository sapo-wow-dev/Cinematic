# Shoulder Cam turns glide: test ledger
Goal: the turn to an NPC you talk to, and to an enemy you target, glide over ~3 s with no steps (a player's stutter report, 2026-12-09)
Code: Camera/ShoulderCam.lua (ns.ShoulderTurnStrength); test Dev/ShoulderCamTest.lua `shoulderglide`

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the game's focus follow the strength itself (so a strength step is a snap)? | forever | YES, ~0.1-0.2 s behind | the "ramp" map run 2026-11-11 (Tools/shoulder-test-plan.md); the player's report |
| Q2 | Can an addon read where the camera looks, to measure the glide? | forever | NO: only GetPlayerFacing; the NPC's plate spot refused | ShoulderCamTest.lua talk run notes |
| Q3 | With the curve back, are the strengths written every frame along it (no step > 0.04 of full)? | forever | YES: talk in+back 529 writes, biggest 0.007 of full; enemy in 257 / back 252, biggest 0.006, back gaps <= 0.043 s (95 fps) | run 1 q3348 |
| Q4 | Does the turn look smooth to the eye, in and back, talk and enemy? | forever | talk: smooth both ways. enemy: in smooth, JUMPED turning back (after Esc), though our writes were smooth and the log says the soft target was held (SoftTargetEnemy 3). Whether the game's focus kept the soft target: not known (not readable) | run 1 q3348 |
| Q6 | Why does the enemy turn jump back after Esc with smooth writes? Did it on v2.1.41 too? | forever | open | - |
| Q5 | Writes and cost per turn now | forever | talk in+back: 1048 writes (yaw+pitch), 649 ms in all, 0.62 ms a write, ~1.2 ms a frame while easing at 94 fps; enemy in 506 writes 312 ms, back 497 writes 310 ms. camwrites q f0f3 ran with Shoulder Cam off: no strength write timed | run 1 q3348, qf0f3 |

## Plan tree
Q3 yes + Q4 yes -> merge, release v2.1.49. Q3 yes + Q4 no -> the stutter isn't our strength writes: the log's gaps and fps say where; don't merge. Q3 no -> something else writes in steps (the log names the writes); don't merge.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-09 | shoulderglide (q3348), perf camwrites (qf0f3) | Q3, Q5; Q4 talk | Q4 enemy back jumped: cause not known (Q6). Talk 'glide back' FAIL was the test's: the held close makes MERCHANT_CLOSED come after the glide; Judge now splits at full strength |
