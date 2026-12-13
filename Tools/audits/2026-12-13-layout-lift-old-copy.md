# Cinematic layout: an old copy's bottom stack stays where the game has it (fix card)
Fix: on WoW Forever a Cinematic layout made before 2026-12-13 had its extra action button, talking head, loot rolls and the rest of the game's bottom stack raised about 110, onto its own swing timers and cooldown rows, with nothing clicked
Found by: checkup 2026-12-13 (read in the code; the overlap worked out from the places, not seen in game)
Code: Profiles/Layouts.lua: ns.LayoutStack's block (Holds, Wanted)
Clients: forever (the block runs on no other)
Base: 5d1a8b25

## Before / after
- Before: the lift (38c40d20, never released) asked only for the layout's name. An old copy places the cast bar, cooldown rows, Tracked Buffs and swing timers itself, so what was left in the game's stack came up from 35 to about 146, where its swing timers (142) and rows sit. 38c40d20's subject says an old one stays as it is.
- After: raised only while one of those seven frames is in the game's own place, so an old copy keeps the game's 35, as in v2.1.55.

## Who relies on the old behavior
- Players: nobody, never released.
- Other features: ns.LayoutStack (the dev test) reads the two heights only. Follow HUD: slides the frames, not the stack.
- Other addons: none.
- Tests that encode it: none (layoutstackmatrix.lua's old copy asks for its cast bar alone, the same).

## States (the matrix)
Which of the frames the layout places (none, all, the cast bar alone, all but it, all but the swing timer) x the stance bar up x in a fight. Bars' reach, vehicles, locked stacks, other layouts: layoutstackmatrix.lua, unchanged.
Test: Tools/offline/layoutoldliftmatrix.lua

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| layout-old-lift | placed=old | over our bars | the game's 35 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more question as the game places the stack (the cast bar answers it on the new layout, seven calls on an old one), nothing between. Someone on an old copy who reset one of those frames in Edit Mode is raised, so that frame clears the bars. Not proven offline: an old copy on the real game with an extra action button up.
