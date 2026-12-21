# Track Quest POIs given back after a cut-off search: test ledger
Goal: Nearby Dots never leaves your quest tracking off for good.
Code: UI/NodeSweep.lua, Profiles/Profiles.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Off and noted, after a /reload: back on, note cleared (the list ready in time)? | forever | YES: on again 6 s after the reload, note nil | run 1 |
| Q2 | Does the game keep a switch made during PLAYER_LOGOUT? | forever | open, not needed: the fix covers both | - |

## Plan tree
Q1 yes: done. Q1 no: the log's state line says whether the list or the timing failed; wait longer or retry.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-21 | /cine debug trackowed (qd7c3) | Q1; the druid's box read off before the test | - |
