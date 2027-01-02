# Your frames: Show below a share with Skycoat or ElvUI (fix card)
Fix: with Skycoat (its player part on) or ElvUI's player frame, a health or power row set below a share, as 50%, never brought the frame up while the game won't say the number
Found by: release review 2027-01-02, v2.1.86 (Skycoat: never released, 016e9728; ElvUI: old)
Code: UI/PersonalResources.lua: LineUp, KeepYourFrameUp
Clients: both (Skycoat is Forever only)
Base: 7a97f7b9

## Before / after
- Before: on Forever, mana under 50% out of a fight (our default) didn't bring the player frame up in CineMode.
- After: it's up while the hidden health or power still changes, as Not full there. So over the share too, till it's full.

## Who relies on the old behavior
- Players: Skycoat's support isn't released. ElvUI: those with a row below a share see their frame more often.
- Other features: Inspect's power lines (LineUp): says up where it said nothing. The personal resource display had the same guess for health.
- Other addons: only frames in ns.NO_SECRET_ALPHA (Support/Skycoat.lua, Support/ElvUI.lua).
- Tests that encode it: skycoat.lua, methods.lua, framehider.lua, powerlinesmatrix.lua: kept.

## States (the matrix)
The alpha kept readable or not, health, mana or energy, the row's Show, the number hidden or not, moving or at rest, how much, in a fight or not.
Test: Tools/offline/keepupreadablematrix.lua forever
Test: Tools/offline/keepupreadablematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| keep-up-readable | kept=yes show=below hidden=yes moving=yes | hidden | up |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only those two addons' players with a number the game hides. Up more than asked (80% and filling, with 50% picked): the game won't say how much. Not seen in game.
Cost: one table read where the answer was none; nothing per frame otherwise.
