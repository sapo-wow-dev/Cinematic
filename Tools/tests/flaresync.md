# FlareUI: only its fades followed: test ledger
Goal: with FlareUI loaded, Cinematic stops reading every own-alpha frame every frame, and nothing it fades flashes.
Code: Support/FlareUI.lua (FollowWrites), Frames.lua (ns.SyncFrameAlpha, ns.SetOwnAlpha), Core.lua (idleTick.SyncAlways), Dev/FlareSyncTest.lua. Card: Tools/audits/2026-12-28-flareui-own-alpha-on-its-fades.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Do FlareUI's fades and our sync fight? | forever | YES offline, with its real fader: a bar we hide never arrives, both loops run every frame, and with a Fast or Slow Show Speed our record of its alpha sticks at 0.04 to 0.12 | flaresyncreal.lua |
| Q2 | Is its fader found in the game, and every writer hooked? | forever | YES: fader reached, 19 frames followed (3 bars, 10 chat windows, 3 cooldown viewers, bags, minimap, menu), no every-frame check | run 1 setup |
| Q3 | Bars, chat, cooldown viewers: any frame drawn at FlareUI's alpha over ours? | forever | NO: 0 of 629 frames, FlareUI mid-fade on 222 of them (gamepad UI off) | run 1 fades |
| Q4 | Its fade ends while we hide them; they come back full | forever | YES: mid-fade on 0 of 252 frames while hidden, all back to full after | run 1 fades |
| Q5 | Opacity while hidden: at its level | forever | YES for the 18 judged; 1 of the 19 wasn't at its hidden level and the log didn't name it (the shot has the mouse on the minimap); the step now names them | run 1 level |
| Q6 | The saving, one session, one addon set | forever | its fades set: 0.466 -> 0.201 ms a frame (57% less); FlareUI as the user has it: 0.344 -> 0.166 (52% less). Update tick 1.00 -> 0.35 calls a frame. One 20 s recording each, old first | run 1 cost |
| Q7 | Does GetAlpha read a looping animation's alpha (its Gamepad UI chat)? | forever | YES: reads 0.40 under it, 0.10 right after our SetAlpha, 0.40 again 0.3 s later. So the pad chat watch stays | run 1 probe |

## Plan tree
Q2 no: the old way runs by itself, the setup step says so; read what differs in its fader. Q3 a flash: the frame's name says which writer has no hook. Q7 no: its Gamepad UI chat needs no every-frame look at all (nothing to read), take the pad watch out; yes: keep it.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 q7f54 | 2026-12-28 | flaresync | Q2-Q7: 13 pass, 0 fail, 0 errors, 0 blocked | FlareUI's chat in the Gamepad UI itself (run had it off); a damage meter held by CineMode at a Fast/Slow Show Speed |

Open, for the next FlareUI run (not worth one alone; card 2026-12-29-flare-held-hide): a bar on its Out of Combat Show, hidden by CineMode, a fight started, CineMode let go: no flash? With its real fader offline: none.
