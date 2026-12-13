# Range Vision: too close, in a fight on the other Classic games (fix card)
Fix: in a fight on Classic games other than WoW Forever, Range Vision asked how near your target is with a call we only know to be allowed on Forever
Found by: audit 2026-12-12 (checkup e6893d10.., Range Vision before its first release)
Code: Visions/RangeHint.lua: TooClose, Near; Core.lua: ns.isForever
Clients: both
Base: b09bb26c

## Before / after
- Before: with an attack that has a least range (Charge, Auto Shot) and the target too close, the game was asked in fights on every client but retail. Retail blocks that in a fight and names Cinematic; nobody has checked the others.
- After: not asked there in a fight. Near or far is told from your other attacks then, as on retail.

## Who relies on the old behavior
- Players: none yet (Range Vision hasn't been in a release).
- Other features: ns.isForever is new, nothing else reads it.
- Tests that encode it: engine rule forever.checkinteractdistance.plain-in-combat (Forever only: still so).

## States (the matrix)
The client (Forever, another Classic game, retail), in a fight or not, 3 to 40 yards, a melee attack on the bars or not.
Test: Tools/offline/rangetooclosematrix.lua forever
Test: Tools/offline/rangetooclosematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-too-close | client=forever game=otherclassic fight=yes yards=3 melee=yes | quiet, asked in a fight | quiet |
| range-too-close | client=forever game=otherclassic fight=yes yards=3 melee=no | quiet, asked in a fight | out of range |
| range-too-close | client=forever game=otherclassic fight=yes yards=6 | quiet, asked in a fight | out of range |
| range-too-close | client=forever game=otherclassic fight=yes yards=40 | out of range, asked in a fight | out of range |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the other Classic games only, with such an attack picked and the target closer than it reaches: in a fight with no melee attack on the bars it reads out of range where it read quiet. Not known: whether those games allow the call.
Cost: none on Forever; elsewhere one InCombatLockdown for such an attack out of reach.
