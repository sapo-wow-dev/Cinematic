# EllesmereUI's addon buttons menu and the minimap: test ledger
Goal: the minimap stays up, and the menu in place, while the mouse is on EllesmereUI's addon buttons menu.
Code: Support/EllesmereUI.lua, Frames.lua (ns.hoverStandIn), Dev/EuiAddonMenuTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the mouse on the menu (an unnamed panel on UIParent) drop the minimap's hover, so the map fades? | forever | hover dropped: YES (48 of 48 samples). Fades: not on OUR button (inDrawer keeps it on the Addon buttons row, which brings the map up); on another addon's button: YES, let go of by our scan 1.8 s in, gone 4 s after | q87bd, qc2f9 |
| Q2 | Does the menu move when the map fades (it's anchored to the group button on the map)? | forever | YES: 198 right and 57 up as the map is parked, from under the mouse | qc2f9 |
| Q3 | Is the menu found through _EBS_CachedAddonButtons' parents, as a fix would? | forever | YES | q87bd |
| Q4 | With the menu standing in for the Minimap, do the map and the menu stay put with the mouse on another addon's button? | forever | YES: hovered 48 of 48 samples, menu moved 0 (was 0 of 48 and 198) | q8e29 |
| Q5 | Do they stay with the menu open and the mouse off it, and does the map fade once it's closed? | forever | YES: gone before the menu (the control), up at 1.00 for 8 s with the menu open and the mouse off it, gone 1.3 s after it closed | q0b01 |

## Plan tree
Q1 yes: the menu stands in for the Minimap (ns.hoverStandIn, as the quest tracker's item layer, B80). Q1 no: the log's focus chain and alpha say what else fades it. Q2 yes: the menu open with the mouse off it moves too, so the map is kept up while the menu is open. Q3 no: find it when it opens another way.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q87bd) | 2026-12-25, Forever, druid, Stormwind | hover | Q3; Q1's hover half | Q1's fade and Q2: only our own button was in the menu, the one case that holds the map up (MinimapButton.lua inDrawer, knowable before the run). Now ours is hidden and two stand-in addon buttons are in it |
| 2 (qc2f9) | 2026-12-25, Forever, druid, Stormwind | hover | Q1, Q2: reproduced as the player says | nothing for the cause; the fix is not built |
| 3 (q8e29) | 2026-12-25, Forever, level 5 rogue, Elwynn Forest beside 3 quest givers | hover | Q4 | Q5: the map never went after the menu closed. No control that it could fade there, minimapQuestGivers left on, and the mouse not logged after the close: the test's fault |
| 4 (q0b01) | 2026-12-25, Forever, level 5 rogue, Elwynn Forest | hover | Q5: 9 pass, both shots seen | nothing for Forever; retail offline only (EllesmereUI not installed there) |

## Reevaluation before run 4
- Broke: that turning off the listed reveals was enough for the map to fade anywhere. Runs 1 and 2 were in Stormwind; run 3 stood beside quest givers with their reveal on (likely what held it, not proven).
- Unknown: Q5 only (up with the menu open and the mouse off it because of the menu; gone once closed).
- Covers: one step. The control (every reveal off by the Reveal row's rule, the map seen gone before the menu opens) makes Q5's "stayed up" the menu's doing; the close logs the mouse and our hovered rows till the map is gone. Can't cover retail: EllesmereUI isn't installed there.
