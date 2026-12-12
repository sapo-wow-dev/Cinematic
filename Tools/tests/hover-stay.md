# A Hover Group's own stay time: test ledger
Goal: each Hover Group can stay its own time after the mouse leaves it (group.stay), in place of the page's Stays after mouseover.
Code: Frames.lua (ns.HoverGroupHold, ns.HoverRowHold, the frames pass's mouse part, ns.CopyHoverGroups), Core.lua (ns.HoldTime's own), Options.lua (the opened group's slider)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Each group goes on its own time, a shared frame on the longer; off, fights only, page off, camera modes | both | yes, 192 states each client (pace quick and calm) | hoverstaymatrix.lua |
| Q2 | The slider saves, says Default or its seconds, and goes back to Default | both | yes | hoverstaykit.lua (the kit's step 4 offline) |
| Q3 | The slider and Hover reach fit side by side in every language | forever | yes after a fix: es, it, ru ran over Hover reach (the width left out the label); it and ru now stack | Menu Lab, groups forced open |
| Q4 | Cost | forever | no slower (0.29 against 0.31 ms a pass, the mouse on it), same garbage | bench, 2026-12-12 |
| Q5 | Real fade times in game (8 and 3 sec) | both | NO in run 2 (Forever): 6.7 and 1.8. Fixed: 7.82 and 2.79 on retail. The fix not run in game on Forever (192 states offline) | run 2 (qdd9f), run 3 (q6ba2) |
| Q6 | The tracker stays up under a mouse resting on it (Blu, Discord, says it fades) | either | yes offline; in game the tracker on retail and the micro menu on Forever, 13 s each at alpha 1.00. What Blu saw: not reproduced, cause not known | runs 2 and 3 |
| Q7 | The slider covers nothing on the real page | forever | yes, alone and beside Hover reach | run 1 (q673f) step 4, two shots |

## Plan tree
Q5 no: the pass's wake times (tickTables.WakeAt). Q6 no: step 5 logs how many reads weren't over the tracker, so a gap between sections (off > 0) tells apart from a fade under the mouse (off = 0). Q7 no: move it by what it names.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q673f) | 2026-12-12, Forever, level 6 mage | bookgroup 4 5 | Q7 (and Q2 in game): 9 pass, both shots seen | Q5, Q6: no tracker on screen, the step skipped. The test's fault: it asked for a tracked quest only in its needs. Now it tracks one itself, or uses the micro menu with an empty log |
| 2 (qdd9f) | 2026-12-12, Forever, level 6 mage, empty quest log | bookgroup 5 | Q6 for the micro menu | Q5 failed: bags gone at 1.8 (meant 3), micro and xp at 6.7 (meant 8). The hold counted from the last whole pass with the mouse on, not from the mouse leaving; passes are far apart while it rests. In HEAD too (the matrix's pace=calm fails there), so Default was short for everyone. Fixed in Frames.lua (mouseRowsWas). The matrix had only quick passes: pace added. Reads were 0.2 s apart: now every frame |
| 3 (q6ba2) | 2026-12-12, retail, level 90 shaman | bookgroup 5 | Q5, Q6: 5 pass, shot seen | nothing for retail; Forever after the fix not run (it was queued for either client) |
