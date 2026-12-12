# Unit frame rows level with the portrait, Why row for the resource bar: test ledger
Goal: with a portrait shape, the name and bars stay level with the portrait when the game keeps their heights secret; the Why window says the Personal resource bar is on screen when it is
Code: Style/UnitStyle.lua (BarTall, FitBars, PlacePlate), Frames.lua (ns.PersonalPowerPlace), UI/Why.lua (EntryRect, RowEntries)
Cards: Tools/audits/2026-12-12-unit-rows-secret-height.md, Tools/audits/2026-12-12-why-power-bar.md
Test: Dev/BarNumbersTest.lua step 9, `/cine debug barnumbers 9`; offline Tools/offline/unitrowsmatrix.lua, whypowerbarmatrix.lua, barnumberstest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | What puts the rows 16 too low in the player's picture? | forever | Both bars' heights counted as 0. Offline: both secret = 16.0 low, health alone 10, power alone 6; the picture measures 15.8 | unitrowsmatrix on the old code, 2026-12-12 |
| Q2 | Are the rows level with the portrait on your frame and the target's with the fix (Neon, petal)? | forever | YES, both off by 0.0, no dark box. With heights that could be read: the secret case itself is proven offline only | run 1, shots 163634 163637 |
| Q3 | Are the heights secret as you target someone, or in the 3 s after, out of a fight? | forever | NO: 20 and 10 the whole time (a player, Stormwind, druid out of form). When they go secret is still open | run 1 |
| Q4 | Is the Why window's Personal resource bar row on screen while the bar is drawn? | forever | YES. The box it gives reaches about 15 units under the drawn bar, so something empty under it counts too (which isn't known) | run 1, shot 163639 |

## Plan tree (step 3)
Q2 no -> the log has each place it's worked out from. Q3 secret at some time -> when the game does it, for an engine rule. Q3 never secret -> the cause in the game stays open (a form change, a fight's end); the fix doesn't rest on it. Q4 no -> the place line says whether the bar was found or its place is secret.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qa444) | 2026-12-12 | `/cine debug barnumbers 9` | Q2, Q3, Q4: 3 PASS, errors +0, blocked +0 | When the game keeps the heights secret: they were readable throughout. The fix doesn't rest on it |
