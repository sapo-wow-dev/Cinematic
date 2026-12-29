# What Cinematic costs with ElvUI: test ledger
Goal: know what Support/ElvUI.lua costs, and fix only what the numbers show is worth it.
Code: Support/ElvUI.lua (FollowFades, the scanner), AddonSupport.lua (ns.SetPlateFrameAlpha), Dev/ElvUIPartyTest.lua (step cost), Tools/offline/elvuicost.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does ElvUI's range fade start over when nothing changed? | forever | Only on a frame whose own alpha we hold away from ElvUI's (it reads ours back): every 0.2 s, about 4.6 a second a frame. Untouched frames: only as the range changes. | ElvUI's code + elvuicost.lua |
| Q2 | Does that grow with a raid? | forever | NO, by the replay: party and raid members fade with their header, their own alpha is never ours. | elvuicost.lua |
| Q3 | What do the hook, the own-alpha hook, the plate hook and our scan part cost in the game? | forever | Scan part 105 us a round, 13 rounds in 60 s (0.0003 ms a frame); own-alpha hook 1.09 us a call, 4.9 a second; plate hook 1.75 us a call, 0.03 a second. The fade hook: NOT measured in game (0 calls: no frame was hidden). | q8231 |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q8231) | 2026-12-28 | elvuiparty cost, forever, solo, 77.7 fps, 14 plates | Q3 but for the fade hook | The fade hook in game. The step turned only the Always ticks off; the save's friendly target tick kept ElvUF_Target up (ours 1.00), so nothing started over. The step now turns those rows off in every list and stops early if none is hidden (not run in game yet). |

## Decision (2026-12-28)
Left alone. With the replay's calls (13.8 fades and 73 of our writes a second, solo and hidden) and the game's 1.09 us a call, the
own-alpha hook would be about 0.001 ms a frame at 77.7 fps: an estimate, not a recording. A fight with a raid: only replayed.
