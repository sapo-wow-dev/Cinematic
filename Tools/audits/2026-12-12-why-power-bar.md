# Why window: the Personal resource bar and Cine Mana Bar rows are on screen when their bars are (fix card)
Fix: the Why window said NOT ON SCREEN, the game has nothing to show there, with the bar up
Found by: player's picture 2026-11-25 (Tools/discord-inbox/2026-11-25-weird-little-bug-with-prd-930691); known since Tools/tests/prd-kill.md Q8
Code: Frames.lua: ns.PersonalPowerPlace (new); UI/Why.lua: EntryRect, RowEntries
Clients: both
Base: 4ff0d999

## Before / after
- Before: those two rows' frames are stand-ins with no size, so they never counted as on screen, and Inspect couldn't pick them.
- After: the game's own power bars (and the Cine Mana Bar) say where the row is. Hidden or not made: not on screen, as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs EntryRect RowEntries CinematicPersonalPower`.)
- Players: none; the line was wrong.
- Other features: Inspect picks the smallest frame under the cursor, so the power bar now gives its own row, not the health bar's.
- Other addons: their bars on these rows have entries of their own, unchanged.
- Tests that encode it: ledger prd-kill Q8 says "always, from code": a finding, answered by this fix.

## States (the matrix)
The row, the display shown or not, the bar shown, hidden or not made, its place secret or not, the row up or faded.
Test: Tools/offline/whypowerbarmatrix.lua forever
Test: Tools/offline/whypowerbarmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| why-power-bar | which=prdpower display=shown bar=shown place=clean | not on screen | on screen, the bar's place |
| why-power-bar | which=prdpower display=shown bar=shown place=secret | not on screen | on screen |
| why-power-bar | client=retail which=prdmana display=shown bar=shown place=clean | not on screen | on screen, the bar's place |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: what the Why window and Inspect say, nothing that shows or hides.
Cost: only while the Why window or Inspect is open: the bars already found (looked for again at most every 60 passes),
one kept table, no garbage.
