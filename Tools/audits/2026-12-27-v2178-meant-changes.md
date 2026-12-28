# v2.1.78: the matrix cells that changed since v2.1.77 on purpose (declaration only: no code fix)
Fix: none. Retail's nameplate preview is the game's own plate since 7c697548, so its cells differ from v2.1.77's.
Found by: release v2.1.78 (prerelease, "audit matrices vs v2.1.77"); the expectations OK'd by the user 2026-12-27 in 7c697548.
Code: none
Clients: retail
Base: v2.1.77

## Before / after
- Before: retail's settings previews drew a plate of ours, and the pages' size checks found no game plate there.
- After: they show the game's own nameplate, sized as on Forever.

## Who relies on the old behavior
- Players: the preview looks like their real nameplates; the commit subject says so.
- Other features: Style General's and Combat Text Style's pages use the same preview.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| ct-preview-plate-retail | copy=built where=demo | on=drawn shown=yes lift=27.5 | on=game shown=yes lift=66.0 |
| plate-fit-size-retail | page=drawer | no game plate | * |
| plate-fit-size-retail | page=style | no game plate | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/ctpreviewplatematrix.lua | retail, copy built | drawn, lift 27.5 | game, lift 66.0 | the user 2026-12-27 (7c697548) |
| Tools/offline/platefitsizematrix.lua | retail | no game plate | Forever's sizes | the user 2026-12-27 (7c697548) |

## Risk
low: a declaration only.
