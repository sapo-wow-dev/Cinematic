# Range Vision works while you're dead (fix card)
Fix: dead or a ghost with an enemy targeted, every part of Range Vision still showed, played and moved the camera
Found by: audit 2026-12-12; the user, 2026-12-12: "range vision should not work while you are dead"
Code: Visions/RangeHint.lua: TargetWhyNot (the master gate), YouDead, Listen and its events
Clients: both
Base: 73939b3e

## Before / after
- Before: no part asked whether you were alive. After: from your death till you're back alive nothing of it shows, plays or moves the camera, a new enemy targeted as a ghost included. Feigning death isn't dead. Back alive with an enemy still targeted, it comes back, not as a crossing.

## Who relies on the old behavior
- Players: none yet (dev copy only). The settings page's Test still plays while you're dead: you asked for it there.
- Other features: none read the gate (Dev tests only).
- Tests that encode it: none.

## States (the matrix)
Each part (the rows' looks, the camera's two, the sound, a press, a click) by what happened to you: alive, died, the game's answer late, a ghost, a new target as a ghost, turned on as a ghost, feigning, resurrected, back at your corpse.
Test: Tools/offline/rangedeadmatrix.lua forever
Test: Tools/offline/rangedeadmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-dead | you=died | * | * |
| range-dead | you=diedlate | * | * |
| range-dead | you=ghost | * | * |
| range-dead | you=newtarget | * | * |
| range-dead | you=turnedon | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: dev copy only. Not proven offline: the game's own order of events as you die, and what it says of a hunter feigning death.
