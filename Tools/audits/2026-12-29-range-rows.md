# Range Vision: three rows that went by the wrong answer (fix card)
Fix: a click or press used an old range answer; a second row's Spell icon and Show for at least followed the first row's rules
Found by: audit 2026-12-29 (the user picked it)
Code: Visions/RangeHint.lua: ns.RangeClickAnswer, OnPress, the mark's ns.RangeVisionHere(markRow), KEEP.stays
Clients: both
Base: 7cb91f07

## Before / after
- Before: with a range you set yourself and nothing else checking, Click and An attack is too far kept the last answer for that target. Under you's icon on its second row obeyed the first row's Show in. A second Screen edge or Camera row snapped off at another target.
- After: asked as you click or press; the icon's own row; every Edge and Camera row finishes its time.

## Who relies on the old behavior
- Players: who has a second row: its own settings now count
- Other features: none
- Other addons: none found.
- Tests that encode it: rangehint.lua, rangekeep.lua, rangepress.lua pass as they were

## States (the matrix)
The three matrices in the file: a set range (row, range, where the target stood and stands); the icon's row and each Show in; each Edge and Camera row and its time.
Test: Tools/offline/rangeauditmatrix.lua forever
Test: Tools/offline/rangeauditmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-set-yards | row=click range=set was=in now=out | in | out |
| range-set-yards | row=click range=set was=out now=in | out | in |
| range-set-yards | row=press too far range=set was=in now=out | nothing | shows |
| range-icon-here | icon=second first=here second=not | icon up | no icon |
| range-icon-here | icon=second first=not second=here | no icon | icon up |
| range-keep-rows | row=Camera2 keep=3 | up, gone | up, stays |
| range-keep-rows | row=Edge2 keep=3 | up, gone | up, stays |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low. Three small fixes in one file, one matrix each.
Cost: one item question a click or press with a set range (up to three if the game is silent); the rest none.
