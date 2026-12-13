# Leatrix Plus support: test ledger
Goal: Leatrix Plus's own XP bar fades like the game's, and the minimap buttons it makes for other addons hide cleanly (a player's comment, 2026-12-13, client not said).
Code: Support/LeatrixPlus.lua, Frames.lua (IsAddonMapButton, TameIconFade, ns.FindMinimapHeader); Dev/LeatrixPlusSupportTest.lua (the ready recipe and `/cine debug leatrix`); offline: Tools/offline/leatrixkit.lua (the test itself). Forever: not installed on retail.
Notes on the addon: Tools/addon-kit/addons/Leatrix_Plus.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does anything of ours fade its XP bar? | forever | NO: on screen at 1.00 with both rows hidden and in CineMode | run 1 step 3, shots 062448, 062456 |
| Q2 | Do the game's own bars stay at 0 under it through our fades? | forever | YES, 0.00 hidden and shown | run 1 step 3 |
| Q3 | Is each copied minimap button on the Addon buttons row, hidden by it, and kept hidden as Leatrix Plus sets its alpha? | forever | YES, all three copies and both originals, 0.00 | run 1 step 5, shot 062511 |
| Q4 | Does a button outlast the map going into CineMode, its Hide addon buttons off? | forever | open: the player's own Minimap row keeps the map up in CineMode, so the PASS says nothing | next run: hide the Minimap row by its key first |
| Q5 | The same over a real pass of the mouse, with it on? | forever | buttons come up and go at once; the map stayed up, so beside a hiding map it's open | run 1 step 6; next run as Q4 |
| Q6 | Does our fade fight its button bag's own fade (an animation since 1.60.31)? Are the buttons in it gone once it closes? | forever | no flicker, all gone after it closes. But the buttons stand at 1.00 from its first frame while the bag is at 0.02: they ignore its fade in (seen in the numbers, not in a shot). Its fade is too gradual for the test's turn count to be sure | run 1 step 8 |
| Q7 | Is its header found in the Glass theme, which has no background in its backdrop? | forever | NO: not faded, an empty strip stays over the map in CineMode | run 1 step 8, shots 062558, 062618 |
| Q8 | With its square map, does the blue quest outline hide when the map is faded full size (a fight, the cursor sweep)? | forever | NO offline: its SetMaskTexture hook puts the square mask back over our blank one. Not seen in game with it on | Tools/offline/leatrixmask.lua; UI/NodeSweep.lua:989; Leatrix_Plus.lua:19828 |

## Plan tree
- Q1 no: find the bar by its rows' parts, fade it as the Experience bar does. Q2 no: hold the game's bars at Leatrix Plus's 0.
- Q3 no: the log says who fades the button and its parent. Q4 or Q5 no: the watch lines say when it's over the map and whether its own fade was running.
- Q6 flicker: follow the bag's own alpha, hooked. Buttons left up: the log says on what parent.
- Q7 no: tell the header by its edge and height, not its background.
- Everything passes in Q3-Q6: not reproduced here; ask the player for /cine log and what they see.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q0d82) | 2026-12-13 | leatrix | Q1-Q3, Q6, Q7 | Q4, Q5: the test didn't hide the Minimap row, so the map never went. It must, and the verdict must SKIP when the map stayed up |
