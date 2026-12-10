# Capitals (ns.IsInCity): test ledger
Goal: a capital reads as a city by its zone's name AND its map's zone (eefc923c), on every client's capitals
Code: Core.lua (CITY_AREA_IDS, ns.CityMapZone, ns.IsInCity); test Dev/EventFactsTest.lua step capitals

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Each retail capital's area name (C_Map.GetAreaInfo) has a zone map (type 3) of the same name? | retail | NO for Dalaran (4395, 7502) and Oribos (10565): their maps of that name are all Dungeon (type 4): Dalaran 125/126 under 127 Crystalsong Forest, 626-629 under 619 Broken Isles, 501/502 under 13, 2305-2307 under 947, 41 Micro under 42 Deadwind Pass; Oribos 1670-1673 under 1550 The Shadowlands. YES for the other 12 (Silvermoon City 5 zone maps) | run 1 (q6290) |
| Q2 | Every floor/room map (Dungeon, Micro, Orphan) under it climbs back to it (ns.CityMapZone)? | retail | YES for every floor under a capital's zone map. Same-name maps elsewhere don't: Orphans Stormwind City 1012 (under 13), Orgrimmar 1534 (under 12; 86 is under 85, fine), The Exodar 775 (12), Shattrath City 594 (572 Draenor: WoD's Shattrath, not the capital), Valdrakken 2135 (1978); Dazar'alor's 1163/1164 Micro under 1165 climb fine. Which of these a player stands in, and when, is not known | run 1 (q6290) |
| Q3 | A zone map inside a capital's zone map (its own name), where IsInCity would say no? | retail | none seen: every capital zone map's parent is a zone or continent of another name (logged) | run 1 (q6290) |
| Q4 | Forever's capitals: Stormwind 1453 a zone of its name | forever | yes | q-logs 2026-12-09 (Core.lua comment) |
| Q5 | GetRealZoneText standing in each retail capital = its area name? | retail | open, not covered (needs travel) | |

## Plan tree
Q1/Q2 yes for all -> finding closed (Q5 stays a known gap, the same as before eefc923c: the name check is older).
Q1 no for one -> that capital never reads as a city on retail: add its zone map's name (or the map id) to the check; then need Q5 for it.
Q2 no -> SUB_MAP misses that map type, or a floor's parent is another zone: widen CityMapZone's climb.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-10 | q6290 eventfacts capitals (retail, hands off) | Q1 (Dalaran, Oribos: no zone map, IsInCity says no there), Q2, Q3 | Q5 (needs travel); what the fix counts (a Dungeon map of a capital's name as the city): the user's call |
