# Range Vision: looks play when they should, in their own color (fix card)
Fix: claws once a session, "Going out" looks flashed coming in, an arrival went on on the next enemy, an old look flashed as Range Vision came back on, By spell school used the wrong spell
Found by: audit 2026-12-28 (Range Vision, bugs like B267-B269)
Code: Visions/RangeLooks.lua: Draw, Wake, RangeLooksNewTarget, LookColor; Visions/RangeArrive.lua: Claws; Visions/RangeStage.lua: the picture
Clients: both
Base: 1a0632fe

## Before / after
- Before: claws did not slash for an enemy targeted straight from another, nor once Show in had hidden them; looks with When Going out of range flashed as you came in; a flash went on on the next enemy's plate; Range Vision off and on with a camera look flashed the old edge; every look had Under you's icon's school color, or none.
- After: claws slash once for each enemy; Going out looks play nothing coming in; an arrival ends with its enemy (the screen's edge plays out); nothing flashes as it comes on; each look has its own row's school color, kept as it fades.

## Who relies on the old behavior
- Players: By spell school with different spells per row shows different colors. No setting changes.
- Other features: the page's picture.
- Other addons: none.
- Tests that encode it: rangelooks.lua compares the edge with the mark's color: same with one color (passes as it was).

## States (the matrix)
Claws: first, next or cut short enemy, Show in on or off then on. Arrivals: every When; the next enemy. Off and on: with each camera look. Color: school or one, Under you's icon or none, target up or dropped.
Test: Tools/offline/rangeplaytimematrix.lua forever
Test: Tools/offline/rangeplaytimematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-claws | client=forever | nothing | slashes |
| range-claws | client=retail | nothing | slashes |
| range-arrival-when | when=leave | plays | nothing |
| range-arrival-next | client=forever | played, then still plays | played, then over |
| range-arrival-next | client=retail | played, then still plays | played, then over |
| range-off-and-on | client=forever | flashes | nothing |
| range-off-and-on | client=retail | flashes | nothing |
| range-school-color | by=school | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: motion only. Not proven offline: how it looks.
Cost: By spell school asks the row's kept spell for each look drawn, only while looks move.
