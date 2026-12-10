# Style: a Smart row's Look keeps Nameplates On only while it reaches a plate (fix card)
Fix: a Smart row with a Look of its own (or Default's Look) kept the Nameplates page On at the settle even with the marks shown nowhere, where that Look draws nothing
Found by: checkup 2026-12-10 (b459d96a..476a363a); the user's call 2026-12-10: "Count it only while shown"
Code: Style/StylePages.lua: ns.styleChanges.handlePlateStyle (Smart's part)
Clients: both
Base: 215b709a

## Before / after
- Before: any row with a Look of its own, or Default's Look, counted as "Nameplates changes something", so the settle (login on the update, a profile loaded or reset, The game's theme, a page's Default) left the page On even with the marks' Show in row on nowhere, the Style tab off, or the row itself not shown: the Look drew on no plate.
- After: a row's own Look counts while the marks show (their Show in row on somewhere, the Style tab on) and that row is shown; Default's Look while the marks show and any row (Default's own included) is shown, as PlateParts.lua's FittingRow hands a plate a shown row only. Otherwise the page goes Off as at the game's look. Smart's marks, colors, opacity and sizes count as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PlateRowHasLook styleChanges.handlePlateStyle othersMarkLook targetArrowLook`, read.)
- Players: those with a row's Look set but its marks shown nowhere and the plates otherwise at the game's look: Nameplates now goes Off at the settle; their Look drew nothing before either. Turning the marks on again needs the page On (as any page the settle turned off).
- Other features: ns.SettleStyleToGame's callers. PlateLooksOn and the plates' pass untouched.
- Other addons: none.
- Tests that encode it: Tools/offline/stylegameplatemarksmatrix.lua's "look=row" pin (on everywhere): changed (see Expectations changed); stylegameoffmatrix.lua kept (checked below).

## States (the matrix)
stylegameplatemarksmatrix.lua: the marks' Always, a Show in tick, the rows, the Style tab, and the look: none, your target's row's own (its text size), or Default's (its outline; not its text size, which Nameplate Quick's theme reads as an edit).
Test: Tools/offline/stylegameplatemarksmatrix.lua forever
Test: Tools/offline/stylegameplatemarksmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-game-off-plate-marks | look=row tab=off | switch=on | switch=off |
| style-game-off-plate-marks | look=row always=off tick=none | switch=on | switch=off |
| style-game-off-plate-marks | look=row rows=new | switch=on | switch=off |
| style-game-off-plate-marks | look=default tab=off | switch=on | switch=off |
| style-game-off-plate-marks | look=default always=off tick=none | switch=on | switch=off |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/stylegameplatemarksmatrix.lua | look=row pin | switch=on in every cell | switch=on only with the marks shown and a row shown for it (rows=new: off) | the user 2026-12-10: "Yes, OK the pin change" |

## Risk
low: only players with a Smart row's Look, the marks shown nowhere and the plates otherwise at the game's look. Not proven offline: the Look on real plates (the stand-in has no plates; the rule follows FittingRow and ShownMarkRows as read).
Cost: SettleStyleToGame's callers only: a row's Show and a few Look keys per Smart row, no garbage.
