# Plates: Classic's debuff gap from the game's numbers no longer scales the border with Height (fix card)
Fix: Name in bar's debuff gap, worked out from the game's numbers (no preview), grew Classic's border with the Nameplate Style page's Height; the game sizes that border once (SetSize) and Height only sets the bar container's height
Found by: checkup 2026-12-09 (Tools/checkups.md, 9ec7bfbb..df77aa38), checked in Blizzard_NamePlateUnitFrame.lua (UpdateAnchors)
Code: Plates/PlateQuickPage.lua: GameDebuffsHang
Clients: both (Classic style only)
Base: b3d92a1c

## Before / after
- Before: Classic nameplate style, Height 150%, then Name in bar (or the welcome window's Cinematic layout): the debuffs hung 24 over the bar instead of 14, floating above the border; at 70%, 12 instead of 18, over it.
- After: the gap goes by the border's own height: 14 at 150%, 18 at 70%, 17 at 100% (as before).

## Who relies on the old behavior
(`python -I Tools/audit.py refs GameDebuffsHang PlateQuickGameDebuffsHang healthBarBorderHeight`, every hit read.)
- Players: Classic style with Height not 100% who pick Name in bar or the Cinematic theme. A pick saved earlier is read back against the new number (within 2): it may read edited once.
- Other features: DebuffsHang (the Quick tab, the Cinematic theme, the welcome window's layout switch).
- Other addons: none.
- Tests that encode it: Tools/offline/platequick.lua step 8 (Classic at Height 100%: 17, unchanged); the Modern cases (unchanged).

## States (the matrix)
The style (Modern-type, Classic) x Height (70%, 100%, 150%); both clients.
Test: Tools/offline/platehangmatrix.lua forever
Test: Tools/offline/platehangmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-hang | style=classic height=70 | healthBar 12 | healthBar 18 |
| plate-hang | style=classic height=150 | healthBar 24 | healthBar 14 |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Classic style with Height not 100% only; cost unchanged (one multiply fewer, per pick). Not proven in game: the border's height under a resized container (from Blizzard's source; the preview's measuring, ns.PlateQuickMeasuredDebuffsHang, can compare in a run).
