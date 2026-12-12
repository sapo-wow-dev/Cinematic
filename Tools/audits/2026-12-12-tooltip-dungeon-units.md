# Tooltips: Show in rules, colors and the objects' row know a dungeon mob's tooltip (fix card)
Fix: in a dungeon the game keeps whose tooltip it is secret, so a mob's or NPC's counted as tipother: a rule hiding enemies' or friends' tooltips showed them all; and a tooltip refilled for the next thing hovered kept the last one's decision
Found by: player case 2026-12-12 (support: "Tooltip parameters disappearing in instances"); proven in game, runs q9f5b, q930a
Code: Effects.lua: ns.TooltipUnitToken, TooltipUnitIsEnemy, ns.HearTooltipMoves, ns.OnTooltipShow. Style/TooltipStyle.lua: ColorOf, ColorName. UI/TooltipParts.lua: ReadWorldObject
Clients: both (retail not run in game)
Base: 0d74c1e3^
(The card and its matrix were written right after the fix's commit, not before it.)

## Before / after
- Before, in a dungeon: tipenemy and tipfriendly knew no mob or NPC. Their name and border stayed the game's and gray with Tooltip Style's colors on. With the objects' Quest row different in its two columns, a mob's tooltip faded out and in again for nothing.
- After: the unit frame's own unit, or the unit under the mouse, is asked instead. Same as in the open world.
- Before, moving straight from one thing to another (the tooltip stays up ~2 s and is filled again): the first one's decision was kept if either name was secret, or the two had the same name.
- After: decided again for each thing the mouse lands on, in the same frame.
- A button's tooltip with a secret unit and no unit of its own: still not known (tipother), as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs TooltipUnitIsEnemy StillChecked UnitSecret`: our own code only; no Support file, settings update, built-in profile, offline or Dev test. The other functions' callers read by hand.)
- Players: one with a rule naming tipenemy, tipfriendly or tipother who plays dungeons gets what the rule says there. tipother no longer takes in mobs there.
- Players with Hide until the mouse is still, in the open world too: moving straight onto a second unit or object of the same name now hides it till the mouse is still, as a different name always did. Before, it stayed up.
- Other features: the hover words (hoverenemy...) ask the mouse already: unchanged. ShowAgain and the mouse-still hide: unchanged.
- Other addons: none.
- Tests that encode it: none. (hoverwords.lua as it was before 0d74c1e3 fails on the code since: the in-game test it plays gained its instance step in that commit, which the old script never answers. Not the fix.)

## States (the matrix)
World or dungeon; the thing hovered (mob, NPC, object, yourself); what was hovered before (nothing, each kind, one of the same name); whose tooltip (the world's, a unit frame's, a button's); Hide until the mouse is still on or off; the reported rule in a fight or one that shows all; the page and CineMode on or off; the objects' Quest row. 296 cells a client, all pinned.
Test: Tools/offline/tooltipdungeonmatrix.lua forever
Test: Tools/offline/tooltipdungeonmatrix.lua retail
Also: Tools/offline/tooltipmap.lua (the event not heard with the page off; one decision for a fresh tooltip; another addon's tooltip left alone).

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
Open world: only from=samename.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tooltip-moves | place=dungeon to=mob | * | * |
| tooltip-moves | place=dungeon to=npc | * | * |
| tooltip-moves | place=dungeon from=mob | * | * |
| tooltip-moves | place=dungeon from=npc | * | * |
| tooltip-moves | place=dungeon from=samename | * | * |
| tooltip-moves | place=world still=off rule=all from=samename to=mob | tipenemy shown decided 0 | tipenemy shown decided 1 |
| tooltip-moves | place=world still=off rule=all from=samename to=npc | tipfriendly shown decided 0 | tipfriendly shown decided 1 |
| tooltip-moves | place=world still=off rule=all from=samename to=me | tipfriendly shown decided 0 | tipfriendly shown decided 1 |
| tooltip-moves | place=world still=off from=samename to=object | tipother shown decided 0 | tipother shown decided 1 |
| tooltip-moves | place=world still=wait rule=all from=samename to=mob | tipenemy shown decided 0 | tipenemy hidden decided 1 |
| tooltip-moves | place=world still=wait rule=all from=samename to=npc | tipfriendly shown decided 0 | tipfriendly hidden decided 1 |
| tooltip-moves | place=world still=wait rule=all from=samename to=me | tipfriendly shown decided 0 | tipfriendly hidden decided 1 |
| tooltip-moves | place=world still=wait from=samename to=object | tipother shown decided 0 | tipother hidden decided 1 |
| tooltip-kinds | page=on cine=on place=dungeon owner=world unit=mob | tipother shown | tipenemy hidden |
| tooltip-kinds | page=on cine=on place=dungeon owner=unitframe unit=mob | tipother shown | tipenemy hidden |
| tooltip-kinds | page=on cine=on place=dungeon owner=world unit=npc | tipother shown | tipfriendly hidden |
| tooltip-kinds | page=on cine=on place=dungeon owner=unitframe unit=npc | tipother shown | tipfriendly hidden |
| tooltip-colors | place=dungeon owner=world unit=mob | name the game's edge 0.6 0.6 0.6 | name 0.8 0.1 0.1 edge 0.8 0.1 0.1 |
| tooltip-colors | place=dungeon owner=unitframe unit=mob | name the game's edge 0.6 0.6 0.6 | name 0.8 0.1 0.1 edge 0.8 0.1 0.1 |
| tooltip-colors | place=dungeon owner=world unit=npc | name the game's edge 0.6 0.6 0.6 | name 0.1 0.6 0.1 edge 0.1 0.6 0.1 |
| tooltip-colors | place=dungeon owner=unitframe unit=npc | name the game's edge 0.6 0.6 0.6 | name 0.1 0.6 0.1 edge 0.1 0.6 0.1 |
| tooltip-object | place=dungeon later=cut unit=mob | fades out and in | stays |
| tooltip-object | place=dungeon later=cut unit=npc | fades out and in | stays |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: players with the Tooltips page on, in dungeons; outside, only same-named things hovered one straight after the other. Cost: two or three cheap calls a tooltip fill in a dungeon, one decision per thing hovered, nothing per frame, no garbage but the decision's own table.
In game: run q5914 (Forever, outside with the game's Map restriction on: 5 PASS, 0 errors). Not proven in game: a real dungeon since the fix, a real fight, a friendly NPC, a unit frame's tooltip there, retail.
