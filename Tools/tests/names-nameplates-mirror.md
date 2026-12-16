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

## A Respect Blizzard box on each Names tab (2026-12-15)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q5 | Each Names tab's box and line on screen, inside the page | both | forever: yes (qf038, 40 PASS, shots opened); retail: yes (q9021, 40 PASS, shots opened) | /cine debug findtabs respect |
| Q6 | The game's dropdown and our line agree on all five NPC Names choices, in the game's words | both | forever: yes, all five, both NPC lines, a three-line French-length line clears the rows (qf038); retail: yes (q9021, 40 PASS, shots opened) | same |

## Reevaluation before run 4
Broke: runs 2 and 3 (qab7a, q6742) each failed on which tab was open when a line was read: the page refreshes a tab's lines as the tab shows, so a hidden tab reads stale. q9021 read the Friendly NPCs line from a hidden tab; qab7a fixed that and left the Enemy one hidden; q6742's long-line check ran after the loop ended on the Friendly NPCs tab.
Unknown: only the French-length three-line line (rows under it clear it, in game). The dropdown agreement and lines inside the page passed in q6742 (38 pass). Retail is queued (q9021's half) and unrun.
Covers: run 4 picks the Enemy tab, then makes the long line and checks it ends above the rows.
