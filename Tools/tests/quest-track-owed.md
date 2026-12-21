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

## 2026-12-21: the Minimap page's box and the once-only repair (card Tools/audits/2026-12-21-quest-pois-option.md)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q3 | Off with nothing owed: does a login turn it back on once? | forever | YES: on after the reload, marked done | qb84d |
| Q4 | Does the box sit clear under the minimap's rows, and do its clicks write the game's setting? | forever | YES: under the rows, covers nothing, off and on read back (3 shots) | qb84d |
| Q5 | Is minimapTrackedInfov4 saved per account or per character? | forever | Per character | qb84d |

## Reevaluation before run 4
- Broke: nothing in the fix itself. Run 1 proved it; runs 2 and 3 were the user's separate quest-area outline question (dot-sweep-parked.md). This run is new work: the box and the repair.
- Unknown: does a login turn a stuck setting back on (Q3); does the box sit clear and write the game's setting (Q4); is it saved per account or per character (Q5)?
- Covers: step stuck + repaired answer Q3 and Q5; step box answers Q4. Not covered: a second character, retail (no box there).
