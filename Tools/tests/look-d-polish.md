# Look D polish (Nameplate Style tabs): test ledger

The user's shot of the Cast Bars tab, 2026-12-11, and their two crops after. Test: `stylestudio lookc` (Dev/StyleStudioTest.lua's LookD checks).

## Runs

- qdf5b (run 1): 251 pass, 5 fail. Cast Bars right (no gold box, Guides chip, Colors squares, edges). Fails: last tab 2 px short (rounding), Layout's own Guides not a chip, Default's Colors check wrong (it has words). Probes: no texture round the cast icon (the gold was the picked part's box); the grey ground is the game's UI-CastingBar-Background.
- q2abf (run 2): 256 pass, 0 fail. Its Layout shot: the rows sat on the card's left edge once the card took the stage's edges.
- qdcc0 (run 3): 256 pass, 5 fail, all the new row-margin check measuring in screen units (14 read 9). Layout's rows inset. Its shot: Layout's card top ran along its first list (no tabs, no margin over the rows). The user's crops: rounded bottoms on the tabs behind, a gap in the card's side under the picked first tab.

- qdbd2 (run 4): 262 pass, 5 fail, all the row-margin check again: box() is left x the frame's own effective scale, so the divisor is the card's effective scale, not its ratio to UIParent's (the rows were 14 in all along). Tabs square on every tab (pass); Layout's pickers under its card's top (pass). Enlarged joins: the crops' gap and notches gone, but under the tabs behind two lines 2 apart (the round art draws its line ~1 in from a frame's edge: PanelRoundEdge.tga rows 2-5 of 32), and the card's top line stopped short of the last tab's squared corner.

- q110d (run 5): 267 pass, 0 fail. Enlarged: one line under the tabs behind, the card's top line to its corners. At 8x: the flat side lines and corner legs sat on the frame's edge, the art's side line ~1 in: a sub-pixel jog where they meet. Moved 1 in.

- q3f34 (run 6): 266 pass, 1 fail: Default's Name part box lit with nothing pointed at by the test, its shot showing the Name tab in its hover look: the real mouse on it (pointing lights a part, by design). The check now leaves out a spot or tab under the mouse, logged. 8x corners: the left straight; the right only a shade step where the hovered tab's brighter edge meets the card's. Settled: the user's shot and both crops fixed.

## Reevaluation before run 4
- Broke: run 3 failed only on my new check (screen units, not the card's), and both visual misses (Layout's card top, the tab corners) were seen only in shots, never checked; the shots were looked at whole, not enlarged at the joins
- Unknown: do the tabs read square at the card on every tab, and does Layout's card clear its pickers, with the check now in the card's units
- **Covers:** lookc answers all of it in one hands-off run: the tabs-square check on every tab, the row-margin and pickers-under-top checks in units, and each tab's shot enlarged at the tab/card joins before reporting
