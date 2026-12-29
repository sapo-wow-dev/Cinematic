# Fewer whole frames passes, 2026-12-29: test ledger
Goal: fewer whole frames passes out of fights, nothing a player sees changes
Code: Frames.lua (ns.CalmLook, ns.UpdateFadingFrames), Core.lua (framesPass.EventLook)
Cards: Tools/audits/2026-12-29-fewer-frames-passes.md, -secret-fade-steps.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | The same as the old code, state by state and over recorded minutes? | both | yes | Tools/offline/calmlookmatrix, framesdirty timed, secretease steps |
| Q2 | Does a fade under real secret health run in the steps and end on the game's curve? | forever | yes: 1 whole pass and 41 steps (38 passes the old way), on the curve at the end both ways | run 1 (q6243) |
| Q3 | Does the look miss anything the whole pass finds there? | forever | no: nothing in 19 checks, standing still in Stormwind | run 1 (q6243) |
| Q4 | What does each save, ms a fade and ms for twenty events? | forever | a fade 62.5 -> 4.5 ms; twenty events that change nothing 34.8 -> 11.3 ms (20 passes -> 1) | run 1 (q6243) |

## Plan tree
Q2 no: the log says whether the frame was under secret health and on the curve; the whole pass back for it (secretFade). Q3 misses: the log names the frames, each gets its line in tickTables.FightLook. Q4 not cheaper: calmLook goes back out. "Not proven" for the fade: the player frame wasn't under secret health, no answer from that run.
The save in play: a normal /cine profiler 120 after it, not A/B.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-29 | /cine debug perf cine fewerpasses (q6243) | Q2 to Q4. 8 PASS, no errors | the save in real play: a normal /cine profiler 120. The events were set by code, and each came with a look before it: in play the first after 5 s without one still has the pass |
