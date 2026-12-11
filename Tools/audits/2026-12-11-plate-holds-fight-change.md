# Nameplate Style holds: a pick changed in a fight takes after it (fix card)
Fix: a held nameplate Style or Plate size (or aura scale, debuff padding) picked again in a fight stayed the old pick after the fight, till the next settings change or loading screen
Found by: checkup 2026-12-11 (the Nameplate Style holds, 146c9c6e, c5331d43)
Code: Style/PlateHealthStyle.lua: HoldPlateStyle, ns.ApplyStyleHolds (the numbers' branch)
Clients: both
Base: e619d939

## Before / after
- Before: holding style a (or a Plate size, aura scale, debuff padding), you picked b in a fight. The let-go was refused (plate settings can't change in a fight), but b went into the hold's values; the hold, still on, then found nothing to do, and nothing waited for the fight's end. The game kept a after the fight.
- After: in a fight nothing of the hold changes; the fight's end works it out again and b takes. Picks to or from The game's in a fight already waited for the fight's end and still do. The ticks were right already (HoldTick says no in a fight).

## Who relies on the old behavior
(`python -I Tools/audit.py refs ApplyStyleHolds HoldPlateStyle ApplyCVarSet`)
- Players: none: the old pick staying was the bug.
- Other features: Core's ns.ApplyCVarSet unchanged (still returns early for a secure set in a fight). The Held Game Settings page reads set.values: in a fight it now shows the held value, not the one waiting.
- Other addons: none.
- Tests that encode it: Tools/offline/plategameholds.lua step 4 (a tick in a fight: unchanged), Tools/offline/platestylelogoutmatrix.lua, platestyleyoursmatrix.lua, resumematrix.lua (no fight: unchanged).

## States (the matrix)
Which setting (the nameplate Style, Plate size, creatures' Buffs tick); from The game's or a; to The game's, a or b; in a fight or not; read at once or after the fight's end.
Test: Tools/offline/plateholdsfightmatrix.lua forever
Test: Tools/offline/plateholdsfightmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-holds-fight | setting=style from=a to=b fight=yes read=after | a | b |
| plate-holds-fight | setting=size from=a to=b fight=yes read=after | a | b |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a pick changed during a fight while another is held. Cost: one InCombatLockdown() call per number setting (3) and one in HoldPlateStyle each time the holds are worked out (settings change, login, fight end, loading screen); nothing per frame, no garbage. Not proven offline: the game's own refusal (offline InCombatLockdown is a stand-in); the fight's end in game (PLAYER_REGEN_ENABLED, heard while a hold waits: the numbers by `pending`, the Style by its watcher while held or picked).
