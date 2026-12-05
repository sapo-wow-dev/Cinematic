# Nameplates: a bar slot's change reads only that slot for the yards rings (fix card)
Fix: every ACTIONBAR_SLOT_CHANGED made the next yards question read your whole spellbook and all 180 bar slots again (1.37 ms on the bench), even when the slot's spell can't change a ring: the Enemies in yd fade's worst runs, 0.8 to 2.4 ms, in the recordings of 2026-12-04/05
Found by: audit 2026-12-05 (the Enemies in ~30 yd fade)
Code: Frames.lua: the rings block (SlotSpell, RingRange, Spells, rings.watch's OnEvent, IsRingSpell, SlotChangesRings, LookForRings)
Clients: both
Base: 91c9f733

## Before / after
- Before: any of the rings' events (a bar slot, page, form, spells, talents, entering the world) set rings.dirty: the next ask read everything again.
- After: ACTIONBAR_SLOT_CHANGED with a slot 1-180 asks that slot alone at the next ask: the whole read only when the spell that left it held a ring, or the one now in it is new and has yards no spell took (plain range, no least range, harmful or helpful). Slot 0 (every slot) and every other event: the whole read, as before. ns.perfOld.ringSlot gives the old way.

## Who relies on the old behavior
- Players: none: the rings (and so every Within / Past answer) are the same in every cell.
- Other features: LookForRangeSpells (the old bands) still gets rangeLookAt put back on every event, unchanged; ns.YardsRingInfo, ns.YardsRings, /cine debug range (read the same rings).
- Other addons: none.
- Tests that encode it: Tools/offline/platedistance.lua (rings checks: SPELLS_CHANGED, ACTIONBAR_SLOT_CHANGED with no slot = whole read, passes), Dev/PerfTest.lua "a ring ask after a bar event" bench (fires the event with no slot: still the whole read).

## States (the matrix)
old (ns.perfOld.ringSlot) yes/no; the event: a slot with nothing changed, a new spell whose yards are taken (Jab 20), a new spell with new yards (Lance 36), a ring's spell leaving (Bolt), a non-ring spell leaving (Charge, a least range), slot 0, SPELLS_CHANGED.
Test: Tools/offline/ringslotmatrix.lua forever
Test: Tools/offline/ringslotmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| ring-slot | old=no event=same | harmful=20:Shock,30:Bolt helpful=40:Heal within36=false reads=1 | harmful=20:Shock,30:Bolt helpful=40:Heal within36=false reads=0 |
| ring-slot | old=no event=jab | harmful=20:Shock,30:Bolt helpful=40:Heal within36=false reads=1 | harmful=20:Shock,30:Bolt helpful=40:Heal within36=false reads=0 |
| ring-slot | old=no event=chargeLeft | harmful=20:Shock,30:Bolt helpful=40:Heal within36=false reads=1 | harmful=20:Shock,30:Bolt helpful=40:Heal within36=false reads=0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: rings and answers unchanged in every cell (both clients). Not proven offline: how often the game fires ACTIONBAR_SLOT_CHANGED in play (cooldowns, procs) and with which slots; a spell on a bar only (not in the spellbook) that held a ring and is swapped out on a page or form change still goes the whole read (those events aren't slot events). A ring spell whose range changes with no slot, spell or talent event keeps the old yards till the once-a-minute read, as before.
