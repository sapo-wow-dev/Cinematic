# Unit frames: a bar's numbers back once a look of ours comes off (fix card)
Fix: on WoW Forever, turning a portrait shape or a sleek theme (Slate, Obsidian, Carbon) off lost the health number till a /reload
Found by: player case 2026-12-12 (Tools/tests/bar-numbers.md), runs qd674 and qadf1
Code: Style/UnitStyle.lua: PutBackNumber, UsualPlace; Style/UnitFrameParts.lua: ns.UNIT_TEXT_PLACES (the places, shared)
Clients: forever (retail unchanged)
Base: 090c5d41

## Before / after
- Before: with Unit Frame Style on, a portrait shape (or a sleek theme) turned on and off again left your frame with no health number, on mouseover or with Status Text on, till a /reload.
- After: the number goes back to where the game has it.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PutBackNumber TEXT_PLACES`, every hit read.)
- Players: no one; the number was gone. A number whose place can be read goes back as read, as before.
- Other features: PutBackNumber's two callers (FitBars, DressSlab). The Style preview draws its own numbers from the same places (BarTexts), unchanged.
- Other addons: none in Support/.
- Tests that encode it: none; the ledger's Q7 to Q11 are this bug.

## States (the matrix)
The frame (player, target, focus, pet), the look (a portrait shape, a sleek theme), how it comes off (the look back to
the game's, Unit Frame Style off), whether the numbers' place can be read, the client. Out of fights only: both
callers stop in one.
Test: Tools/offline/barnumbersbackmatrix.lua forever
Test: Tools/offline/barnumbersbackmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| bar-numbers-back | client=forever place=secret look=circle frame=PlayerFrame | lost lost lost / lost lost lost | L2 R-2 C0 / L2 R-2 C0 |
| bar-numbers-back | client=forever place=secret look=circle frame=TargetFrame | lost lost lost / lost lost lost | L2 R-3 C0 / L6 R-7 C0 |
| bar-numbers-back | client=forever place=secret look=circle frame=FocusFrame | lost lost lost / lost lost lost | L2 R-3 C0 / L6 R-7 C0 |
| bar-numbers-back | client=forever place=secret look=circle frame=PetFrame | lost lost lost / lost lost lost | L0 R0 C0 / L4 R0 C2 |
| bar-numbers-back | client=forever place=secret look=slab frame=PlayerFrame | L2 lost lost / L2 R-2 C0 | L2 R-2 C0 / L2 R-2 C0 |
| bar-numbers-back | client=forever place=secret look=slab frame=TargetFrame | L2 lost lost / L6 R-7 C0 | L2 R-3 C0 / L6 R-7 C0 |
| bar-numbers-back | client=forever place=secret look=slab frame=FocusFrame | L2 lost lost / L6 R-7 C0 | L2 R-3 C0 / L6 R-7 C0 |
| bar-numbers-back | client=forever place=secret look=slab frame=PetFrame | L0 lost lost / L4 R0 C2 | L0 R0 C0 / L4 R0 C2 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a number whose place can't be read, on Forever, as a look comes off. In the languages where the game sets these
numbers a point or two higher (Localization.lua), one put on its usual spot sits that much lower till a /reload; before, it
was gone. Drawn there in game on the player frame
(run q3fd9, 7 PASS); target, focus and pet offline only.
Cost: runs only as a look comes off, a few table reads for each number, no garbage.
