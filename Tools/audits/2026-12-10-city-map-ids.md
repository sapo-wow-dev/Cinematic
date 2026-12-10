# Capitals: Dalaran and Oribos count as cities on retail again (fix card)
Fix: since eefc923c a capital needed a zone map of its name above your map; Dalaran's and Oribos's maps are floors under Crystalsong Forest, the Broken Isles and The Shadowlands, so neither read as a city on retail
Found by: audit 2026-12-10 (checkup, eefc923c), proven by run q6290 (Tools/tests/city-capitals.md Q1)
Code: Core.lua: ns.IsInCity (CITY_MAPS)
Clients: both (the map ids are retail's; Forever never reports them)
Base: 1be1eda2

## Before / after
- Before: in Dalaran (Northrend or the Broken Isles) or Oribos, the city's settings (city Show in rows, the city tint, the city camera...) didn't apply on retail.
- After: those floors (Dalaran 125, 126, 626-629; Oribos 1670-1673) are those cities, with the zone's name still a capital's first.

## Who relies on the old behavior
(`python -I Tools/audit.py refs IsInCity CityMapZone cityByMap`.)
- Players: retail players in Dalaran or Oribos since eefc923c (unreleased: v2.1.50's checkup).
- Other features: every city rule (ns.PlaceKind "city", Show in's city row, the tint's city look).
- Other addons: none.
- Tests that encode it: Tools/offline/valuewords.lua (the map unasked outside capitals: unchanged, the name gate first).

## States (the matrix)
The map you're on (Stormwind's zone 84 and orphan 1012, Dalaran's floors 125/126/627/628/501/2305, Oribos's 1670/1671, WoD's Shattrath 594, Valdrakken's zone 2112) x the zone's text a capital's name or not.
Test: Tools/offline/citymapidsmatrix.lua forever
Test: Tools/offline/citymapidsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| city-map-ids | map=125 zone=capital | not | city |
| city-map-ids | map=126 zone=capital | not | city |
| city-map-ids | map=627 zone=capital | not | city |
| city-map-ids | map=628 zone=capital | not | city |
| city-map-ids | map=1670 zone=capital | not | city |
| city-map-ids | map=1671 zone=capital | not | city |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: ten map ids, only after the zone's text is already a capital's. Not proven in game: GetRealZoneText standing in each (ledger Q5, needs travel); a patch renumbering these maps would drop them back to "not a city", not to a wrong city.
