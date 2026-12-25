# Another addon's frame in a Hover Group: test ledger
Goal: the mouse on a frame added by hand to a Mouseover group brings the group up, as hovering its bars does (B156).
Code: Frames.lua (ns.HoverByRect, ns.IsEntryHovered, tickTables.FocusOnly / WorldHover / ProbeKind, ns.HOVER_BY_RECT)
Offline: Tools/offline/addonrecthover.lua, addonrecthovermatrix.lua; card Tools/audits/2026-12-24-addon-rect-hover.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the mouse on Vital Frame (its mouse off outside Edit Mode) bring up its group? | forever | NO: 5 s on it, bar and frame at 0.00 | run 1 (q8b54) |
| Q2 | Does counting it by its rect (ns.HOVER_BY_RECT) bring the group up? | forever | yes, both to 0.93 | run 1 part 2, shot |
| Q3 | Does it with the frame taking the mouse (says the mouse being off is the cause)? | forever | yes, both to 0.92, so the mouse being off is the cause | run 1 part 3 |
| Q4 | Hovering the bar brings Vital Frame up | both | yes offline, and the player says so | not in run 1: one mouse action only |
| Q5 | With the fix (ns.HoverByRect), does the mouse on Vital Frame bring up its group? | forever | yes, both to 0.94 | run 2 (qbde0), shot |
| Q6 | Vital Frame gone from under the still mouse: does the group fade? | forever | yes, both to 0.03 | run 2, shot |
| Q7 | Which loaded addon frames now count by their area, and does any look wrong (size, cursor)? | forever | with only Vital Frame and SpellActivationOverlay loaded: VitalFrameMain 200 x 200 and VitalFrameSkills 155 x 120 by their area, the alerts left out. Other addons' frames: offline only | run 2 |

## Plan tree
Q1 no, Q2 yes, Q3 yes: the cause is proven; build frames added by hand that let the mouse through as hovered by their rect.
Q1 no, Q2 no: the log's rect, focus and hovered rows lines say which part answers no.
Q1 yes: not the player's case: ask for their /cine log.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q8b54) | 2026-12-24, Forever 71619, level 6 warrior, Vital Frame 1.1.3 | customhover | Q1 no, Q2 yes, Q3 yes: the cause is proven | nothing; the same command must PASS once the fix is in |
| 2 (qbde0) | 2026-12-25, Forever 71619, level 6 warrior, Vital Frame 1.1.3 | customhover | Q5 yes, Q6 yes, Q7 for the 3 frames loaded | other supported addons' frames in game (only 2 addons were on), retail in game |
