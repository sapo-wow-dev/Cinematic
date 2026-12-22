# Camera input in the Log: test ledger
Goal: a player's scenes ending "(camera)" show what counted as input; the Why Log lists camera input, walking and jumping.
Code: Camera/Camera.lua (ns.CameraInputWhy), Camera/CameraScripts.lua (Finish), UI/WhyChanges.lua (EVENTS, Poll), UI/WhyPanel.lua (Log button), Dev/CameraInputLogTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Is the new code what runs, the Log button reads Log, opens the Log | forever | yes | qc068 steps 1-2 |
| Q2 | Does the Log list camera input start/stop with its cause | forever | yes | q02e6 step 3 |
| Q3 | Does a scene ended by input log "(camera) - last input: ..." | forever | yes | q02e6 step 3 |
| Q4 | Does the Log list walking (start/stop) and jumping (left the ground/landed) | forever | open | run 4, step 4 |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qc068 | 2026-12-22 | camerainputlog | Q1, Q2 | Q3: the test's script was ended by walking (test setup) |
| qdc33 | 2026-12-22 | camerainputlog | - | Q3: script ran out its 30 s first (test setup) |
| q02e6 | 2026-12-22 | camerainputlog | Q3 | - |

## Reevaluation before run 4
- Broke: nothing in the code: runs 2 and 3 were my test's setup (walking ended the script, then its 30 s ran out).
- Unknown: only Q4, the new walking and jumping lines (added after run 3, at the user's request). Steps 1-3 are proven and left out of a normal run.
- Covers: step 4 asks for one walk of a few steps and one jump; it checks all four lines. Offline: whychanges.lua pins each line and the nil flag. Not covered: swimming, flying, mounts (IsFalling stays false flying).
