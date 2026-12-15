# Names and Nameplates mirrored tabs: test ledger
Goal: Names' tabs are Target, Enemy, Friendly, Friendly NPCs, Extras like Nameplates'; Nameplates' Friendly tab has Recent allies (and TRP3 players) rows.
Code: Options.lua, Effects.lua, Core.lua, Plates/FollowGame.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Each Names row lands on its new tab (Enemies, EnemyMinions, Critters on Enemy; Friends, GroupMembers, RecentAllies on Friendly) and shows on screen | forever | open | /cine debug findtabs mirror |
| Q2 | The Nameplates Friendly tab's Recent allies row is on screen | forever | open | same |
| Q3 | /cine why runs with plateAlwaysRecentAllies ticked, no error | forever | open | same |
| Q4 | A real ally's plate shows with the row ticked | forever | NOT covered: needs an ally in the zone | offline: Tools/offline/plateallyrow.lua (alpha) |

## Plan tree
Q1/Q2 yes -> done. No -> a row on the wrong tab: fix GROUP_SECTION / FRIENDLY_KINDS. Q3 error -> fix the Why lists (Effects.lua).

## Runs
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|
| 1 | 2026-12-15 | /cine debug findtabs 2 (q117e) | Q1, Q2: 11 PASS, 0 errors, all 10 shots opened: Names tabs read Target, Enemy, Friendly, Friendly NPCs, Extras; Enemy holds Enemy players, Minions, Hostile NPCs, Neutral NPCs, Critters; Friendly holds My name ... Recent allies; Nameplates Friendly has Recent allies under Group members' Minions | Q3 only half: the test turns CineMode off, so /cine why said "CineMode is off" and never reached the row's reasons. Q4 needs an ally. |
