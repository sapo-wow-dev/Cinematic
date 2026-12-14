# DaylightUI: cooldowns in fights, minimap on Always: test ledger
Goal: with DaylightUI, its cooldown rows come up in fights and its minimap stays up when asked to.
Code: Support/DaylightUI.lua (AREAS), Frames.lua (VisualAlpha, IsCombatShowOn), Dev/DaylightUISupportTest.lua (dlshow)
Player report 2026-12-14, version and client not said. Read against DaylightUI 2.8.4 (installed, Forever).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | In combat ticked: are DaylightUI's cooldown icons up in a fight? | forever | YES, when ticked before the fight: layout, 30 icons and the game's 3 viewers at 1.00 (DaylightUI 2.8.4, level 40 druid) | qc987 |
| Q2 | In combat unticked: hidden in a fight (the row's default)? | forever | YES, hidden (layout, 5 icons and the game's viewers at 0) | q367c |
| Q3 | Always on the Minimap row: are the map and DaylightUI's info panel up? | forever | YES, both at 1.00 (the player says no on theirs, tried twice) | q367c, the user's screenshot |
| Q4 | Forced to show: the same? | forever | YES, both at 1.00 | q367c |
| Q5 | DaylightUI's own fade on for its panel: does it win over Always and forced? | forever | YES: map and panel at 0 with ours at 1.00 (its own alpha 0.00); the coordinates, calendar and tracking button stay up, floating | q367c + screenshots |

## Plan tree
Q1 yes, Q2 yes -> a setting: point to the In combat tick. Q1 no -> our bug: the log has each frame's own and our alpha.
Q3/Q4 yes -> Always works here; Q5 yes -> DaylightUI's fade is one way to see it fade (a lead, not the player's cause). Q3 no -> our bug.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q367c) | 2026-12-14 | /cine debug dlshow | Q2-Q5 | Q1: the test changed the tick mid-fight, which by design counts from the fight's end (Frames.lua fightTicks). Test bug, knowable from the code before the run. Step fixed: ticked before the fight; map step proven |
| 2 (qc987) | 2026-12-14 | /cine debug dlshow solo fight back | Q1 | nothing: 1 PASS, 0 errors, 0 blocked |
