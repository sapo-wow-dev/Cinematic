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
| Q5 | Do the scenario section's parts refuse addon code (CanBeAccessedInContext false) in a dungeon fight or encounter? | retail | NO: every part reachable, limits forced on and in a real fight | q2687 steps locks, fight |
| Q6 | Faded by a quest's reveal, then brought back while they refuse: stuck at 0 after? | retail | NO, they never refuse; back whole after the fight | q2687 steps locks, fight |
| Q7 | The tracker let go (its page's Show in off, or no row left that fades) mid-reveal: stuck at 0? | retail | YES (Show in off): header and boss list left at alpha 0, tracker at 1. All rows Always: same code, not run | q2687 step letgo, shot 122210. Fixed after it (ns.QuestFocusLetGo), proven by q28b0: all parts back at 1 |

The player wrote again (2026-12-26): with the tracker up, the boss list keeps its place and its tooltips but isn't drawn,
on and off (back once as they reached 90). Q7 is a real bug, but not shown to be theirs: in our shot the headers and
the other quests are gone too, theirs still shows the quests. So runs 1's answer (a setting) wasn't their case.

## Plan tree
Q1 yes, Q2-Q4 yes: a setting (category a), reply with row:quests. Q3 or Q4 no: a stuck fade (FadeRelative kept a
passing alpha as the part's own), a bug to fix; the log names the part. Q1 no: something else hides it, ask for /cine log.
Q5 yes and Q6 yes: the bug; the walk must be run again once the parts can be reached (or restore what it skipped).
Q5 no: the lock isn't it; Q7 yes is then a real way there, but needs a switch flipped mid-reveal: ask the player for /cine log
and /cine why on the empty spot. All no: the same ask, cause unknown.
Not covered: a real boss kill's own event (the reveal is called by hand), Mythic+.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-26 | dungeontracker, retail, Windrunner Spire | Q1-Q4, 6 pass 0 fail | nothing: a setting (category a). Not run: a real boss kill, Mythic+ |
| 2 | 2026-12-26 | dungeontracker whole locks fight letgo, q2687, retail, Windrunner Spire | Q5-Q7, 6 pass 1 fail (letgo: the bug) | How the player's list gets there: their setup isn't known, ask. In the fight step the list stayed at 0 till the fight ended: the test ticked Instances mid-fight, which counts from the fight's end (GetCombatShownFrames), not a finding |
| 3 | 2026-12-26 | dungeontracker letgo, q312e, retail, Windrunner Spire | nothing: skipped | A test bug: the step needed step 1 (whole) in the same run. Each step looks for itself now |
| 4 | 2026-12-26 | dungeontracker letgo, q28b0, retail, Windrunner Spire | Q7 fixed: 1 pass 0 fail, shot 125205 | The player's own way there: their answer |
