# Plate keeper: a faded plate's frame handed to a new plate lets go (fix card)
Fix: on WoW Forever a plate's unit frame still held faded, handed by the game's pool to a new plate, kept the old plate's alpha on the new one (our hook put it there as the new plate's unit was set)
Found by: probe q81b5 (plate-alpha-probe session), 2026-12-04: stack CompactUnitFrame.lua:1518 <- UpdateAll <- CompactUnitFrame_SetUnit <- NamePlateBase ApplyFrameOptions <- SetUnit
Code: Effects.lua: plateKeeper.Check (the reuse guard), plateKeeper.LetGoFrame (gameAlpha), ns.SetPlateAlpha (frame.cinematicPlate)
Clients: both (only WoW Forever's pool hands frames on; a retail plate keeps its frame)
Base: d1666bf9

## Before / after
- Before: a plate fading out goes; within the keeper's 0.25 s its frame comes back on another plate. The new plate showed at the old plate's faded alpha until our own plate code set it again, and if none of ours ran for it (the Nameplates page off, a kind we don't touch), the keeper held it faded for good.
- After: the keeper lets that frame go as the new plate's unit is set (the hook), leaving the game's alpha; or at the net's next look, back at full. Our own plate code then fades it as that plate wants.

## Who relies on the old behavior
(`python -I Tools/audit.py refs plateKeeper LetGoFrame cinematicAlpha`.)
- Players: nothing saved.
- Other features: ns.SetPlateAlpha's callers set frame.cinematicPlate (new, read only by the keeper). LetGoFrame's callers unchanged (no second argument: back at full as before).
- Other addons: an addon that moves the game's unit frame (DaylightUI) changes its parent, not plate.UnitFrame: the guard reads the plate's field, so it doesn't fire for them.
- Tests that encode it: Tools/offline/platekeeperroll.lua (its Released old way runs under plateKeeperGone, which now also skips this guard: unchanged; new checks for the reuse), platekeepermatrix (unchanged).

## States (the matrix)
frame (still on its plate, handed to another, released), path (the hooked range fade, an unhooked set found by the net), client.
Test: Tools/offline/platekeeperreusematrix.lua forever
Test: Tools/offline/platekeeperreusematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-keeper-reuse | frame=given path=hook | 0 held | 0.5 let go |
| plate-keeper-reuse | frame=given path=net | 0 held | 1 let go |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only frames whose plate no longer has them (plate.UnitFrame ~= the frame) are let go; one field read a check (4 a second while held on Forever). Not proven offline: the game's real order on a reuse (q81b5's stack shows the hook runs inside SetUnit, after AcquireUnitFrame set plate.UnitFrame).
