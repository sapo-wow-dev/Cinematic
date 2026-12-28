# Keyboard Map in the settings pages' look: test ledger
Goal: the map looks like Cinematic's own pages: soft gray rounded keys, icons filling them, the ticks under "...".
Code: QoL/KeyboardMap.lua, Media/make_key_cap.py, Dev/KeysBarsTest.lua (step look)
Offline: Tools/offline/keyboardlook.lua (colors, dots, menu, layouts); the lab's keys-* frames (`Tools/style-lab/build.py forever --only=game`)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does a plain texture take SetTextureSliceMargins as a mask does (engine rule any.mask.slice-margins): round corners the same size on every key? | forever | Yes: reads back 8 8 8 8, same corners on wide keys | qc77c, shots |
| Q2 | Are the icons cut to their key's shape, and do they fill it? | forever | No with a mask cut in nine: most icons were scraps on black keys. Now a plain mask | qc77c, shots |
| Q3 | Do the names still fit with the game's own fonts, and does the ISO Enter read as one key? | forever | Yes; one long name cut (NUMPAD5, "Mouse Look on and off") | qc77c |
| Q4 | With a plain mask, are all icons whole? Which way of masking breaks them (none, plain, cut, cut then 0)? | forever | All whole, square and round. None and plain draw right; a cut mask leaves a scrap, and setting its margins back to 0 a strip. The bear icon (Q) was whole every way | q477d, shots |

## Plan tree
Q1 no: stretched corners on wide keys; draw a key in three pieces. Q2 no: the mask's margins, or its own picture. Q3 a name cut: its room.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qc77c | 2026-12-28 | keysbars look | Q1, Q3 | Q2: the check measured the icon's size, not what was drawn; the shots showed the scraps |
| q477d | 2026-12-28 | keysbars look | Q2, Q4 | nothing (the comparison is out of the test again); Retail not run |
