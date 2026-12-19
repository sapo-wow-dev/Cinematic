# EllesmereUI 3D portraits: back up after a fade, over a secret value (fix card)
Fix: when EllesmereUI's own portrait value was hidden by the game, fading a frame back up left the face at our last part-way alpha.
Found by: release review 2026-12-19
Code: Support/EllesmereUI.lua: FollowPortraits' Apply
Clients: both
Base: HEAD

## Before / after
- Before: with "show when health is missing", a 3D face could stay part-faded (or gone) on a shown frame, or show round a hidden one, till the next health change.
- After: the face takes EllesmereUI's own value again as the frame comes fully up.

## Who relies on the old behavior
- Players: no saved setting. Only EllesmereUI users with 3D portraits (the feature is unreleased till v2.1.68).
- Other features: Apply is local to FollowPortraits.
- Other addons: EllesmereUI only.
- Tests that encode it: Tools/offline/euiportraits.lua ("its secret kept while our alpha is 1", still true).

## States (the matrix)
Wrapped (player) or not, EllesmereUI's value (0, part, 1, secret), our alpha before and now.
Test: Tools/offline/euiportraitmatrix.lua forever
Test: Tools/offline/euiportraitmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| eui-portrait | theirs=secret ours=1 | * | secret |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: EllesmereUI 3D portraits only. One more SetAlpha per write while its value is secret. Not proven in game (run q75db saw no secret model value on the way up).
