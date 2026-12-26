# Dungeon objectives in CineMode: test ledger
Goal: a retail player's normal dungeons don't show the tracker's boss list (report 2026-12-26, version not given)
Code: Frames.lua (quests row, QuestFocusTick, ApplyFocus, FadeRelative), Core.lua (IsInDisabledZone)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | CineMode on in a dungeon at defaults hides the whole tracker, boss list too? | retail | YES: tracker alpha 0, CineMode on | qc575 step hidden |
| Q2 | Does a scenario reveal show the section whole? | retail | YES, and it hides again after | qc575 step progress |
| Q3 | After a quest's reveal faded the section, does the Instances tick bring it back whole? | retail | YES, shot 084755 shows all four bosses | qc575 step instances |
| Q4 | The same with Exit CineMode's Dungeons? | retail | YES (read by alpha, no shot) | qc575 step exit |

## Plan tree
Q1 yes, Q2-Q4 yes: a setting (category a), reply with row:quests. Q3 or Q4 no: a stuck fade (FadeRelative kept a
passing alpha as the part's own), a bug to fix; the log names the part. Q1 no: something else hides it, ask for /cine log.
Not covered: a real boss kill's own event (the reveal is called by hand), Mythic+.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-26 | dungeontracker, retail, Windrunner Spire | Q1-Q4, 6 pass 0 fail | nothing: a setting (category a). Not run: a real boss kill, Mythic+ |
