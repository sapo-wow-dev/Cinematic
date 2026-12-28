# Settings answers kept: test ledger
Goal: less of our own work in fights and in cities, nothing a player sees changes
Code: Atmosphere/LowHealth.lua (ns.vitalsLook), Core.lua (ns.FrameKept), Effects.lua, Plates/PlateLayout.lua, Style/PlateCastStyle.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Are the kept answers the live ones after every change? | both | yes | Tools/offline/keptanswers.lua |
| Q2 | Are the calls into the game the same? | forever | yes, all three replays | Tools/perf/ledger.md 2026-12-28 |
| Q3 | What does a kept switch save a call, in the game? | forever | Quest Vision's 2.46 -> 0.35 us, Style's 1.91 -> 0.35 us | run 1 (q91f9), no plates up |
| Q4 | What do Vitals' edges save a frame while drawing, in the game? | forever | 0.283 -> 0.164 ms (-42%), windows old 0.266 / 0.301, new 0.163 / 0.165, 77 fps, out of a fight | run 1 (q91f9) |

## Plan tree
Q3, Q4 lower: done, ledger gets the ms. Q4 not lower: the windows' fps and spread say noise or real; real = take fix 1 out. Q3 not lower: take that one out.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-28 | /cine debug perf cine keptanswers (q91f9) | Q3, Q4: 5 PASS, no errors | - (no plates were up: the per-plate use is the replays' and simturnchurn's) |
