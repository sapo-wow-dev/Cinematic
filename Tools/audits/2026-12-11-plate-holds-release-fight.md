# Nameplate Style holds: let go by /cine stop in a fight (pin card, no code change)
Fix: none needed: the checkup finding said /cine stop in a fight leaves the held nameplate settings after the fight; the matrix shows it doesn't
Found by: checkup 2026-12-11 (ReleaseStyleHolds ignores a refused let-go)
Code: none (read: Style/PlateHealthStyle.lua ns.ReleaseStyleHolds; Core.lua ns.Suspend, combatRetry, RestoreEverything)
Clients: both
Base: e619d939

## Before / after
- Before: /cine stop (ns.Suspend) in a fight: ReleaseStyleHolds' let-goes are refused (HoldTick says no, ApplyCVarSet returns early for a secure set), and it doesn't set `pending` itself. But ns.Suspend registers combatRetry for PLAYER_REGEN_ENABLED in a fight, and at the fight's end, still stopped, it runs RestoreEverything again, ReleaseStyleHolds and every set included: yours come back as the fight ends.
- After: the same; pinned, so a change to Suspend's retry that drops it fails here.

## Who relies on the old behavior
- Players: everyone who stops Cinematic in a fight: yours back at the fight's end.
- Other features: Core.lua's combatRetry (ns.Suspend).
- Other addons: none.
- Tests that encode it: Tools/offline/plategameholds.lua step 6 (stop out of a fight), platestylelogoutmatrix.lua (no fight).

## States (the matrix)
Which setting (the nameplate Style, Plate size, creatures' Buffs tick); held or The game's; the stop in a fight or not; read at once or after the fight's end.
Test: Tools/offline/platereleasefightmatrix.lua forever
Test: Tools/offline/platereleasefightmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
none (no code change). A logout or /reload in a fight: the game refuses the secure settings' writes then (Size, AuraScale, DebuffPadding, SimplifiedTypes, Style: Tools/engine/api/forever-cvars.txt "account,secure"), and the logout can't wait for the fight's end, so ours is what the game saves, for the whole account. What still puts yours back: the next login with Cinematic (Core's RestoreSavedCVars for the numbers and the Style, db.savedCVars kept; ns.ApplyStyleHolds for the ticks, db.savedCVarBits kept). What can't: a login with Cinematic gone or off. Not checked: whether another character's first login (a different profile) finds yours saved. The other tick settings (aura kinds, cast, aggro, info, stacking) aren't secure in that list: a write of yours in a fight at logout might go through, but HoldTick refuses every tick in a fight (Core's name rule) and that's untested in game: a ledger question, not built.
