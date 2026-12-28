# Enemy players' names start on Always: the matrix cells that change (declaration only: no code fix)
Fix: none. The enemy player's name now stays up in a fight where nothing on the Names row was ticked; only for new installs and Resets.
Found by: release v2.1.78 (prerelease, "audit matrices vs v2.1.77"). The default itself: the user, 2026-12-27, "set enemy players name to always for new installs/resets".
Code: none
Clients: both
Base: v2.1.77

## Before / after
- Before: with no Respect Blizzard setting box ticked, an enemy player's plate in a fight showed nothing.
- After: it shows the name. Out of fights and in CineMode nothing differs, nor for any other kind of unit.

## Who relies on the old behavior
- Players from before: they keep the old start, off (update enemyNamesAlwaysV1, checked by Tools/offline/enemynamestart.lua).

## Meant to change
Plates in order: target mob, mob far, mob near, neutral, enemy player, stranger, group member, vendor. Only the fifth one in `fight` differs.

| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| follow-game-settings | boxes=none own=all place=world group=no | out [BAR BAR BAR BAR BAR BAR BAR BAR], cine [BAR - BAR - BAR - - n], fight [BAR BAR BAR BAR - - - n], left [BAR BAR BAR BAR BAR BAR BAR BAR], yours back | out [BAR BAR BAR BAR BAR BAR BAR BAR], cine [BAR - BAR - BAR - - n], fight [BAR BAR BAR BAR n - - n], left [BAR BAR BAR BAR BAR BAR BAR BAR], yours back |
| follow-game-settings | boxes=none own=all place=world group=yes | out [BAR BAR BAR BAR BAR BAR BAR BAR], cine [BAR - BAR - BAR - BAR n], fight [BAR BAR BAR BAR - - BAR n], left [BAR BAR BAR BAR BAR BAR BAR BAR], yours back | out [BAR BAR BAR BAR BAR BAR BAR BAR], cine [BAR - BAR - BAR - BAR n], fight [BAR BAR BAR BAR n - BAR n], left [BAR BAR BAR BAR BAR BAR BAR BAR], yours back |
| follow-game-settings | boxes=none own=enemies place=world group=no | out [BAR BAR BAR BAR BAR . . .], cine [BAR - BAR - BAR . . n], fight [BAR BAR BAR BAR - . . n], left [BAR BAR BAR BAR BAR . . BAR], yours back | out [BAR BAR BAR BAR BAR . . .], cine [BAR - BAR - BAR . . n], fight [BAR BAR BAR BAR n . . n], left [BAR BAR BAR BAR BAR . . BAR], yours back |
| follow-game-settings | boxes=none own=enemies place=world group=yes | out [BAR BAR BAR BAR BAR BAR BAR .], cine [BAR - BAR - BAR - BAR n], fight [BAR BAR BAR BAR - - BAR n], left [BAR BAR BAR BAR BAR BAR BAR BAR], yours back | out [BAR BAR BAR BAR BAR BAR BAR .], cine [BAR - BAR - BAR - BAR n], fight [BAR BAR BAR BAR n - BAR n], left [BAR BAR BAR BAR BAR BAR BAR BAR], yours back |
| follow-game-settings | boxes=none place=world group=no | out [. . . . . . . .], cine [BAR - BAR - BAR . . n], fight [BAR BAR BAR BAR - . . n], left [BAR BAR BAR BAR BAR . . BAR], yours back | out [. . . . . . . .], cine [BAR - BAR - BAR . . n], fight [BAR BAR BAR BAR n . . n], left [BAR BAR BAR BAR BAR . . BAR], yours back |
| follow-game-settings | boxes=none own=fights place=world group=yes | out [. . . . . . . .], cine [BAR - BAR - BAR - BAR n], fight [BAR BAR BAR BAR - - BAR n], left [BAR BAR BAR BAR BAR BAR BAR BAR], yours back | out [. . . . . . . .], cine [BAR - BAR - BAR - BAR n], fight [BAR BAR BAR BAR n - BAR n], left [BAR BAR BAR BAR BAR BAR BAR BAR], yours back |
| follow-game-settings | boxes=none own=friends place=world group=no | out [. . . . . BAR BAR .], cine [BAR - BAR - BAR - - n], fight [BAR BAR BAR BAR - - - n], left [BAR BAR BAR BAR BAR BAR BAR BAR], yours back | out [. . . . . BAR BAR .], cine [BAR - BAR - BAR - - n], fight [BAR BAR BAR BAR n - - n], left [BAR BAR BAR BAR BAR BAR BAR BAR], yours back |
| follow-game-settings | boxes=none place=world group=yes | out [. . . . . BAR BAR .], cine [BAR - BAR - BAR - BAR n], fight [BAR BAR BAR BAR - - BAR n], left [BAR BAR BAR BAR BAR BAR BAR BAR], yours back | out [. . . . . BAR BAR .], cine [BAR - BAR - BAR - BAR n], fight [BAR BAR BAR BAR n - BAR n], left [BAR BAR BAR BAR BAR BAR BAR BAR], yours back |

## Expectations changed
OK'd by the user at the v2.1.78 release.

| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/followgamematrix.lua | enemy player's plate, Respect ticked or not | nothing | the name | the user 2026-12-27 |
| Tools/offline/followgametruth.lua | setup | the default | enemy names set to nothing ticked | the user 2026-12-27 |
| Tools/offline/panelresetmatrix.lua | own=on touch=all way=fightopen | enemyNames among the ones not put back | not among them | the user 2026-12-27 |

## Risk
low: a declaration only.
