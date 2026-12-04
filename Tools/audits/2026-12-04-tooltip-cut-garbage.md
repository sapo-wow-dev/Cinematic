# Tooltips: a refilled tooltip's lines cut with a fraction of the garbage (fix card)
Fix: every time the game refilled a hovered tooltip (TOOLTIP_DATA_UPDATE: a mob's in a fight, ~2.6 a second), the Tooltips page cut its lines again and each cut read the whole quest log again (C_QuestLog.GetInfo: a new table per entry), made tables for its word lists, and a closure per line; the Show hook's check asked the game for the tooltip's whole data table before looking for a unit frame's unit
Found by: /perf 2026-12-04, recording forever-1796363250 (00:47): "UI/TooltipParts.lua hook Show" 31.1 KB a second, 11.02 KB a call (20:28: 7.5 KB a second, ~22 KB a call; the growth was calls, 0.34 -> 2.8 a second, with OnTooltipCleared 0.34 -> 2.6: refills, not a code change, none to the file since)
Code: UI/TooltipParts.lua: QuestTitles (kept till QUEST_LOG_UPDATE), TypedTexts (kinds table made once, texts table used again), IsFactionLine (answer per text kept, 200 at most), IsClassName (no table), FrameUnit (owner's unit read before the data), LinesToCut (reads as file-level functions, one facts table), Same / TooltipUnit / IsWorldObject / IsItemTooltip (no closure). Old path: ns.perfOld.tooltipCut (LinesToCutOld kept whole)
Clients: forever, retail, classic (one file; the quest log read differs only in which API, both kept the same way)
Base: 6936ac42

## Before / after
- Before: a cut with 25 quests in the log: 46.3 KB of garbage (offline, Tools/offline/tooltipcutgarbage.lua); 13 KB with none in it.
- After: 2.7 KB a cut (most of it the game's data table, TypedTexts' one read). The same lines cut in every cell.
- Show hook on a tooltip whose owner has no unit (an action button's, an item's): the game's data table is no longer asked for (one table a show before).

- In game (q2966, Forever, 45 quest log entries): the cut alone 89.03 -> 0.22 KB a call; a whole refill 105.2 -> 16.0 KB, 0.442 -> 0.322 ms; same lines shown.

## Who relies on the old behavior
- Players: none: the lines cut are the same (221 cells, old and new).
- A quest taken or given up: known on the next cut after QUEST_LOG_UPDATE, which the game fires for both (before: read on every cut). Between taking it and the event, a tooltip would still show its line: not seen offline; the event comes with the log change.
- Other features: none read these tables (Snapshot, CutLines, MoveIcons unchanged).
- Other addons: Questie's lines read as before (ns.QuestieTooltipLines each cut).
- Tests that encode it: tooltiplocation.lua, tooltipfaction.lua, tooltipnowait.lua, tooltipgatematrix.lua: all PASS unchanged.

## States (the matrix)
13 tooltip shapes (mob on a quest, a player in a guild, the other faction's player, a party member's short tooltip, an NPC's title, threat and corpse, Questie's titled quest, a typed quest not in the log, blank lines at the bottom, a hidden emptied line, an item's hint, a world object's quest, no unit) x every part shown, then each of the 16 parts taken out alone.
Test: Tools/offline/tooltipcutmatrix.lua forever

## Meant to change
None: `python -I Tools/audit.py diff Tools/offline/tooltipcutmatrix.lua forever --base HEAD`: 221 cells, 0 changed.

## Expectations changed
None.

## Risk
low: the same lines are cut (221 cells, and old and new compared in one load, 251 checks). The quest titles now wait for QUEST_LOG_UPDATE: a log change the game makes without it would leave a quest line up till the next one (not known to happen). One more event frame (QUEST_LOG_UPDATE, sets a flag) runs with the page off too: a table lookup per event. Not covered offline: the game's real tooltip (the sim bench never shows GameTooltip), so the in-game check reads the hook's KB a call.
