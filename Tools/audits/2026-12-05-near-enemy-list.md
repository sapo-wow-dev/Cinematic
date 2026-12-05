# Nameplates: the Enemies in yd fade keeps its enemy plates from events (fix card)
Fix: the Enemies in ~30 yd fade read the game's whole plate list and worked out every plate's side at each look (5 a second), and kept looking with only friendly plates up (a city: 5 looks a second for nothing)
Found by: audit 2026-12-05 (user: "should be gated and event driven ... once we detect an enemy from an event that should be it")
Code: Effects.lua: ns.plates.NearUpdate, ns.plates.NearSync (new), ns.plates.nearFrame's OnEvent (UNIT_FACTION, PLAYER_ENTERING_WORLD added)
Clients: both
Base: 91c9f733

## Before / after
- Before: each look (every 0.2 s with an enemy row on) called C_NamePlate.GetNamePlates (a new table) and, for every plate, UnitIsFriend and PlateKind (up to ~7 game questions); the loop slept only with no plate up at all.
- After: the enemy plates (enemy NPCs, enemy players) and each plate's kind are kept; the list is read again only after NAME_PLATE_UNIT_ADDED / _REMOVED, UNIT_FACTION (that unit's kind; "player": every kind) or PLAYER_ENTERING_WORLD, and only those plates' kinds are worked out. A look then asks only the yards of the enemy plates. No enemy plate up and none fading: asleep (friendly plates no longer keep it looking). Plates look the same; ns.perfOld.nearList gives the old way. The yards themselves are still looked at every 0.2 s: no game event says a plate crossed ~30 yd (SPELL_RANGE_CHECK_UPDATE is the target only; UNIT_IN_RANGE_UPDATE is for group frames, secret payload; Forever API docs).

## Who relies on the old behavior
- Players: none for the look (every alpha in the matrix unchanged). Default on (plateAlwaysNearbyEnemies).
- Other features: UnitRowAlpha reads nearLevels (unchanged); NearCheckSkip, NearWake, the plates' update showing nearFrame (unchanged); Blizzard's own plate frame redoes its reaction on the same UNIT_FACTION (unit + "player"), Blizzard_NamePlateUnitFrame.lua.
- Other addons: none (Support/ files hook NAME_PLATE_UNIT_ADDED for their own plates, not ours).
- Tests that encode it: Tools/offline/platedistance.lua (passes), nearshownmatrix.lua (54 cells pass), nearstep.lua (passes), Dev/PerfTest.lua split-near bench (one full look: now no list read), Dev/PlateRangeTest.lua (reads nearLevels).

## States (the matrix)
old (ns.perfOld.nearList) yes/no; plates up: none, three friends, friends + an enemy NPC inside, + an enemy player outside; then: rest, an enemy NPC plate added inside, the NPC's plate removed, the NPC turned friendly (UNIT_FACTION), a new place (PLAYER_ENTERING_WORLD).
Test: Tools/offline/nearlistmatrix.lua forever
Test: Tools/offline/nearlistmatrix.lua retail

## Meant to change
Every alpha the same; only the cost columns: lists= (the plate list read), sides= (UnitIsPlayer asked: plates' sides worked out), loop= (asleep, looks, fading).
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| near-list | old=no plates=none phase=added | 6=1.00 lists=10 sides=14 loop=fading | 6=1.00 lists=1 sides=5 loop=fading |
| near-list | old=no plates=none phase=zone | no plates lists=1 sides=0 loop=asleep | no plates lists=2 sides=0 loop=asleep |
| near-list | old=no plates=friends phase=rest | 1=0.00,2=0.00,3=0.00 lists=10 sides=3 loop=looks | 1=0.00,2=0.00,3=0.00 lists=1 sides=3 loop=asleep |
| near-list | old=no plates=friends phase=removed | 1=0.00,2=0.00,3=0.00 lists=10 sides=3 loop=looks | 1=0.00,2=0.00,3=0.00 lists=1 sides=3 loop=asleep |
| near-list | old=no plates=friends phase=sides | 1=0.00,2=0.00,3=0.00 lists=10 sides=3 loop=looks | 1=0.00,2=0.00,3=0.00 lists=1 sides=3 loop=asleep |
| near-list | old=no plates=friends phase=added | 1=0.00,2=0.00,3=0.00,6=1.00 lists=9 sides=16 loop=fading | 1=0.00,2=0.00,3=0.00,6=1.00 lists=1 sides=8 loop=fading |
| near-list | old=no plates=friends phase=zone | 1=0.00,2=0.00,3=0.00 lists=10 sides=3 loop=looks | 1=0.00,2=0.00,3=0.00 lists=2 sides=3 loop=asleep |
| near-list | old=no plates=npc phase=rest | 1=0.00,2=0.00,3=0.00,4=1.00 lists=10 sides=13 loop=looks | 1=0.00,2=0.00,3=0.00,4=1.00 lists=1 sides=4 loop=looks |
| near-list | old=no plates=npc phase=added | 1=0.00,2=0.00,3=0.00,4=1.00,6=1.00 lists=9 sides=26 loop=fading | 1=0.00,2=0.00,3=0.00,4=1.00,6=1.00 lists=1 sides=9 loop=fading |
| near-list | old=no plates=npc phase=removed | 1=0.00,2=0.00,3=0.00 lists=9 sides=3 loop=looks | 1=0.00,2=0.00,3=0.00 lists=1 sides=3 loop=asleep |
| near-list | old=no plates=npc phase=sides | 1=0.00,2=0.00,3=0.00,4=0.00 lists=10 sides=16 loop=fading | 1=0.00,2=0.00,3=0.00,4=0.00 lists=2 sides=16 loop=fading |
| near-list | old=no plates=npc phase=zone | 1=0.00,2=0.00,3=0.00,4=1.00 lists=10 sides=13 loop=looks | 1=0.00,2=0.00,3=0.00,4=1.00 lists=2 sides=5 loop=looks |
| near-list | old=no plates=mixed phase=rest | 1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=10 sides=23 loop=looks | 1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=1 sides=5 loop=looks |
| near-list | old=no plates=mixed phase=added | 1=0.00,2=0.00,3=0.00,4=1.00,5=0.00,6=1.00 lists=9 sides=36 loop=fading | 1=0.00,2=0.00,3=0.00,4=1.00,5=0.00,6=1.00 lists=1 sides=10 loop=fading |
| near-list | old=no plates=mixed phase=removed | 1=0.00,2=0.00,3=0.00,5=0.00 lists=9 sides=13 loop=looks | 1=0.00,2=0.00,3=0.00,5=0.00 lists=1 sides=4 loop=looks |
| near-list | old=no plates=mixed phase=sides | 1=0.00,2=0.00,3=0.00,4=0.00,5=0.00 lists=10 sides=29 loop=fading | 1=0.00,2=0.00,3=0.00,4=0.00,5=0.00 lists=2 sides=20 loop=fading |
| near-list | old=no plates=mixed phase=zone | 1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=10 sides=23 loop=looks | 1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=2 sides=7 loop=looks |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: alphas unchanged in every cell (both clients), old=yes cells identical to the base. In game only (not proven offline): a unit's side changing with no UNIT_FACTION for it or for you (a same-faction duel; mind control) would keep its old kind till its plate comes again or you change place; whether the game fires UNIT_FACTION there is not known. Plates already up at a /reload: read at the first look (nearSync starts set).
