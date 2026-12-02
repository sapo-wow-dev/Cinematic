# Combat Text Style: a wand's or bow's PLAYER_SWING leaves no swing's line (fix card)
Fix: each ranged PLAYER_SWING (a wand's Shoot, Auto Shot) left a lineless swing's line of its own for 1.5 s, which a stranger's melee swing on your target could take and show as yours
Found by: in-game run q7217 (a warlock's wand, 2026-12-01)
Code: Style/CombatTextStyle.lua: OnSwing (swingType), the PLAYER_SWING wiring
Clients: both
Base: db8718e^

## Before / after
- Before: PLAYER_SWING fires for ranged shots too (swingType 2; q7217: a wand's Shoot), with no line in its frame: its line comes with the hit 0.2 s on. So each shot became a swing's line nobody's swing would claim; a stranger's swing on your target within 1.5 s took it, drawn as yours.
- After: a ranged PLAYER_SWING (swingType 2) marks no line and leaves none; the wand's hit pairs with its own line, as before. Melee (0 main hand, 1 off hand): unchanged.

## Who relies on the old behavior
(`python -I Tools/audit.py refs OnSwing PLAYER_SWING`, read every hit.)
- Players: nothing saved.
- Other features: the wand rule (ResolveOff, off.wand): unchanged.
- Other addons: none.
- Tests that encode it: combattextpairmatrix.lua (melee PLAYER_SWING cells unchanged), combattextreplay.lua, linekinds, combattextabilitymatrix, linecolors, totemhit (HEAD versions hold).

## States (the matrix)
PLAYER_SWING melee or ranged, a line in its frame or later with the hit, a stranger's swing after, the client.
Test: Tools/offline/combattextpairmatrix.lua forever
Test: Tools/offline/combattextpairmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| combat-text-pair | seq=wandThenStrangerSwing | mine=2 out=0 drawn=s,w | mine=1 out=1 drawn=s |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a hunter's Auto Shot not seen in game yet (swingType 2 assumed for it, from the game's docs: SwingTimerDocumentation, Ranged = 2). Off-hand (1) unchanged.
