# Class themes: the minimap, cast bar and bar 1 follow your changes (fix card)
Fix: a part blocked at login never came back, and your own cast bar look wasn't noticed, till a /reload
Found by: release review (v2.1.82's, 2026-12-30)
Code: Style/Class/ClassKit.lua: Hear, CastAgain, Kit.Wear
Clients: both
Base: c30b1389

## Before / after
- Before: a map that turned, a cast bar on your frame or a standing bar 1 at login: freed, still the game's. Your own cast bar look: the class's stayed over it.
- After: each follows as it changes, after the fight if in one.

## Who relies on the old behavior
- Players: a bar 1 turned upright with the ends on loses them at once.
- Other features: with no class look ever on, nothing is hooked, as before.
- Other addons: none found.
- Tests that encode it: none.

## States (the matrix)
Blocked or free as the look goes on, by what, and after.
Test: Tools/offline/themestwo.lua forever
Test: Tools/offline/themestwo.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| class-kit-listens | starts=blocked by=map then=free | the game's | ours |
| class-kit-listens | starts=blocked by=cast then=free | the game's | ours |
| class-kit-listens | starts=blocked by=page then=free | the game's | ours |
| class-kit-listens | starts=blocked by=bar1 then=free | the game's | ours |
| class-kit-listens | starts=free by=page then=blocked | ours | the game's |
| class-kit-listens | starts=free by=bar1 then=blocked | ours | the game's |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: hooks made as before, only earlier. Not proven offline: Retail's Edit Mode names (a missing one is skipped), and the spell name's place as a look of yours takes the bar.
Cost: up to seven hooks once; the cast page's refresh asks one look at its settings; nothing in play.
