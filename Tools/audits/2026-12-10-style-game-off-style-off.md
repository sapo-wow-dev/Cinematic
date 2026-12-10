# Style: the update's Interface pages Off once Enable Style is on (fix card)
Fix: a player who logged in on the update with Enable Style off kept every Interface page On at the game's look for good: the login step marked itself done though it couldn't look
Found by: checkup 2026-12-10
Code: Migrations.lua: ns.StyleGameOffOnce
Clients: both
Base: 812ef9ca^

## Before / after
- Before: the update's login step (pages at the game's look turned Off) ran its settle, which does nothing while Enable Style (styleGeneral) is off, and still set styleGameOffV1. Turn Enable Style on later and Unit Frames, Action Bars, Tooltips and the rest read On while drawing the game's look, the bloat 952d39f4 removes for everyone else.
- After: with Enable Style off the step waits and is asked again at the next login; the first login with Style on turns those pages Off, a dressed one stays On.

## Who relies on the old behavior
(`python -I Tools/audit.py refs StyleGameOffOnce styleGameOffV1`, read.)
- Players: those with Enable Style off on the update. Until they turn it on, nothing changes (Style off draws nothing). The first login after they turn it on settles.
- Other features: Core.lua PLAYER_LOGIN calls it; Dev/StyleGameOffTest.lua's settle step runs it with Enable Style on (unchanged).
- Other addons: none.
- Tests that encode it: Tools/offline/stylegameoffmatrix.lua (path=update, Style on: unchanged), Tools/offline/stylegameoffkit.lua (unchanged).

## States (the matrix)
The ten pages, their look, every path as before, plus the update with Enable Style off at that login, then on at the next.
Test: Tools/offline/stylegameoffmatrix.lua forever
Test: Tools/offline/stylegameoffmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-game-off | look=game path=styleoff | switch=on dressed=no | switch=off dressed=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with Enable Style off on the update, and only once they turn it on; a page there at the game's look then reads Off (it drew nothing of theirs). Cost: one check per login while Style stays off. Pinned offline: 240 cells, both clients.
Not proven offline: the real login order (Core.lua PLAYER_LOGIN) with Style turned on between two logins.
