# Battlegrounds: a new debuff comes up, and buffs don't flash the whole bar (fix card)
Fix: in a battleground's match auras are hidden from addons with no fight too; the peeks took the out-of-fight way there, where nothing can be read.
Found by: audit 2026-12-28 (Frames.lua)
Code: Frames.lua: ns.AurasHidden (new), the UNIT_AURA watcher, ns.CheckNewBuffIcons; UI/FightBuffs.lua: the cast event
Clients: both (proven hidden on Forever: rule forever.pvpmatch.auras-secret)
Base: 21a3f6f1

## Before / after
- Before: out of a fight in a match, any aura change flashed all your buffs for 3 s, and a new debuff stayed hidden.
- After: as in a fight: just the new buff (all of them with Just the new one unticked), a new debuff comes up and stays till it's gone, an update alone brings nothing.

## Who relies on the old behavior
- Players: none asked for the flash; no setting changes.
- Other features: UI/FightBuffs.lua shows a fight's new buffs; it now hears your casts in a match out of a fight too. "Only after combat" goes by the Calm Timer, as anywhere out of a fight.
- Tests: Tools/offline/debuffpeekmatrix.lua (auras plain) unchanged.

## States (the matrix)
auras plain or hidden, in a fight or not, buff or debuff, gained, lost or updated, Just the new one, Only after combat, on a flight path.
Test: Tools/offline/matchpeekmatrix.lua forever
Test: Tools/offline/matchpeekmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| matchpeek-change | auras=hidden fight=out what=buff change=gain onlyNew=on after=off fly=no | debuff=no held=no buff=all | debuff=no held=no buff=new |
| matchpeek-change | auras=hidden fight=out change=update after=off fly=no | debuff=no held=no buff=all | debuff=no held=no buff=no |
| matchpeek-change | auras=hidden fight=out what=debuff change=gain after=off fly=no | debuff=no held=no buff=all | debuff=yes held=yes buff=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: a match can't be played offline. Not proven: the game's own display (UI/FightBuffs.lua) out of a fight in a match, and a buff refreshed there. An ignored or long debuff comes up in a match, as in a fight: what it is can't be read.
