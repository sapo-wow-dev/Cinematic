# Post-mortem: Support: minimap hides under addon menu (Ellesmere)
Date: 2026-12-25. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/eui-addon-menu.md

## Runs (from the queue's history)
  run 1 q87bd euiaddonmenu hover | why first | answers: Q1 does the mouse on the menu drop the minimap's hover; Q2 does the menu move when the map fades; Q3 is the menu found through its gathered buttons | forever DONE pass=3 fail=1 skip=0
  run 2 qc2f9 euiaddonmenu hover | why missed-state | answers: Q1 does the map fade with the mouse on another addon's button in the menu; Q2 does the menu move when it fades | forever DONE pass=1 fail=3 skip=0
  run 3 q8e29 euiaddonmenu hover | why next-build | answers: Q4 do the map and menu stay put with the mouse on another addon's button; Q5 do they stay with the menu open and the mouse off it, and does the map fade once it's closed | forever DONE pass=7 fail=1 skip=0  WASTED (test-bug)
  run 4 q0b01 euiaddonmenu hover | why test-bug | answers: Q5 does the map stay up because of the open menu with the mouse off it, and fade once it's closed | forever DONE pass=9 fail=0 skip=0

## What went wrong
- Run 1 (avoidable): the only button in the menu was ours, the one case where the bug doesn't show.
- Run 3 (wasted for Q5): no check that the map could fade where the character stood, one reveal (quest givers) left on, and the mouse not logged after the menu closed. What held the map up isn't proven.

## What would have caught it before the run
- Run 1: reading MinimapButton.lua (`inDrawer`) before choosing the button to hover; its comment names EllesmereUI.
- Run 3: a control step, and listing every minimap setting from Core.lua's defaults. The real frames pass offline was written after the run; it would not have shown the reveal.

## Changes made because of it
- .claude/skills/test/SKILL.md section 2: a "stays up" check needs its control first (with the one rule that turns every minimap reveal off); our own button is a special case in other addons' menus.
- Dev/EuiAddonMenuTest.lua: the control, the mouse logged through the close, stand-in addon buttons.
- Tools/offline/euiaddonmenu.lua: the menu opened and closed on the real frames pass, both clients.

## Cause
cause: missed-state
