# Honor art (Crimson, Themes 2.0): test ledger
Goal: know, before any theme is built, whether every painted piece of the Honor mock-up draws on both clients and whether the steel border's square corners can be rounded.
Code: Dev/HonorArtTest.lua, Tools/offline/honorart.lua. Mock-up: Tools/style-lab/out/honor-screen-2.png (git-ignored)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does each of the 7 files draw, with the same picture in the same place? | both | YES, but one: HUD\UIUnitFrame2x is laid out its own way on retail (the gray bar's place holds an orange bar with a dark line) | qddf0 shots |
| Q2 | Which atlas names each piece (so its place is asked, not kept)? | both | Same names and places on both: honorsystem-prestige-laurel, honorsystem-talents-bg, honorsystem-bar-frame, _honorsystem-bar-fill, UI-Frame-Venthyr-Portrait (red rim), Venthyr-NineSlice-Corner*, _/!Venthyr-NineSlice-Edge*, CovenantSanctum-Resevoir-Empty-Venthyr (steel ring), CovenantSanctum-Level-Border-Venthyr (gem plate), Campaign_Revendreth / _Maldraxxus / _Bastion (bands). The gray bar: still open | qddf0 log |
| Q3 | Do masks round the steel corners: one mask cut in nine (SetTextureSliceMargins on a mask), or one per corner? | both | One mask cut in nine: clean, as in the mock-up. One per corner cuts through the stud | qddf0 close-up |
| Q4 | Do the straight steel parts repeat with no seam, at three sizes? | both | They repeat with no seam; where they meet the corner the thin outer red line steps by about 1 px, and the side rails show a dark hairline there (the test cut the corners 1 px short), close up only: use the atlases' own sizes (corners 166 x 166) | qddf0 shots |
| Q5 | Do tints, layers, the stretched gem plate and a live portrait under the rings look like the mock-up? | both | Tints, laurel ring over the live portrait, gem plate, XP bar: yes. Steel ring: its picture has a gray glass middle that covers the face (the mock-up cut it out): the face must be drawn over it. The red rim drew over the big ring: the test's frame levels | qddf0 shots |

## Plan tree
Q1 no on a client -> that piece needs another picture there, or Honor falls back to a plain look. Q2 no atlas -> its place is kept by path, checked per client.
Q3 one mask works -> use it (one mask per panel). Only the corner masks work -> four per panel. Neither -> the thin red rim, already round.
Q4 a seam -> cut the straight parts into full lengths. Q5 -> numbers and tints from the shot.
Not covered: the pieces on the real frames (nothing is built yet), a smaller screen's own sheets.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qddf0) | 2026-12-26 | honorart, both clients | Q1 to Q5 | A gray bar fill that is right on both clients (pick it by atlas), the face over the steel ring, and the rings above the rims: all for the build, checked in its first run |
