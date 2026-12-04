# Tooltips: each line's part kept for the hovered unit (fix card)
Fix: every refill of the same unit's tooltip (the game refills a hovered mob's several times a second in a fight) worked each line's part out again: the unit's type, class and guild asked for, the tooltip's data table read, Questie asked for its lines, and every line run through the part checks. Now the parts are kept for the last unit and used again while its lines are the same word for word
Found by: the tooltip line cut's design follow-up (2026-12-04, after ledger row 41 and run q8826's line-label probe: skipping lines in the game's pre-call covers only the quest lines and routes every tooltip line through the game's addon path)
Code: UI/TooltipParts.lua: keptParts, KeptFits, CutTail (the end of LinesToCut, moved out whole), LinesToCut (uses or fills keptParts); titlesWatch forgets them at QUEST_LOG_UPDATE. Old path: ns.perfOld.tooltipPartsKept (worked out every time, as before)
Clients: forever, retail, classic (one file)
Base: 6c3e7545

## Before / after
- Before: a refill's cut of a mob on a quest: 0.041 ms, 2.66 KB (offline, Tools/offline/tooltipcutgarbage.lua).
- After: 0.013 ms, 0.14 KB when the same unit's lines are the same; a first cut, or any line changed: as before, and its parts kept.
- With Questie up: its lines' table, closure and GUID split no longer made on a kept refill.
- In game (qc9a2, Forever, a quest mob, 10 refills each way): kept parts used on 10 of 10, same rows; the cut alone 0.050 -> 0.030 ms, 0.27 -> 0.28 KB (unchanged: the game's data table is no garbage there); a whole refill 0.374 -> 0.368 ms.

## Who relies on the old behavior
- Players: none: the same lines cut (221 cells; kept and worked-out cuts compared in one load).
- What could change a line's part with its text the same, and how each is covered: the quest log (QUEST_LOG_UPDATE forgets them), the unit turning hostile or friendly (UnitCanAttack read each time), another unit with the same lines (GUID), Questie coming up or going (its switch read each time), the columns (Cut read each time, never kept). The unit's type, class and guild: the same GUID's; a guild change shows in the guild line's text.
- Not covered: a part read from a line the game changes without changing its text or the quest log (none known).
- Other features: CutLines, Snapshot, MoveIcons unchanged; ns.TooltipLinesToCut gives the same answer.
- Tests that encode it: tooltiplocation.lua, tooltipnowait.lua, tooltipcutrows.lua: all PASS unchanged.

## States (the matrix)
13 tooltip shapes x every part shown, then each of the 16 parts taken out alone (the same shape cut again and again: the kept path runs in most cells). The mock's GUIDs are now one per unit.
Test: Tools/offline/tooltipcutmatrix.lua forever

## Meant to change
None: `python -I Tools/audit.py diff Tools/offline/tooltipcutmatrix.lua forever --base HEAD`: 221 cells, 0 changed.

## Expectations changed
None (tooltipcutgarbage.lua +18 checks).

## Risk
low: kept only while every input to a part is the same or read again; any doubt (a secret line or GUID, a failed read, the quest titles not read whole, an object or item) works it out as before. Memory: one table of the last unit's line texts and parts (a dozen entries).
