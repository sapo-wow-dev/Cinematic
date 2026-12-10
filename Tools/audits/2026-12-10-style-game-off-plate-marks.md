# Style: Nameplates kept On while Smart's marks show (fix card)
Fix: a player whose target arrow (or another Smart row) shows through the marks' Show in row had Nameplates turned Off as "at the game's look", and lost the arrow
Found by: checkup 2026-12-10 (952d39f4's review)
Code: Style/StylePages.lua: ns.styleChanges.handlePlateStyle (Smart's marks part), MarksShow, RowDraws
Clients: both
Base: 812ef9ca

## Before / after
- Before: the check for "Nameplates changes something" counted Smart's marks only by the old grid's plate*PartTargetArrow settings, which nothing reads since the Show in rows (only an old update writes them). With the plates otherwise at the game's look, a player who shows the target arrow through the marks' Always (the Cinema and Shoulder Cam profiles set it) or a Show in tick had Nameplates turned Off at login on the update, when a profile loaded and on The game's theme: the arrow and every row's opacity, size and Also color were gone.
- After: Smart counts as changing the plates while the marks show at all (their Show in row: Always, any tick or a rule, and the Nameplates page's Style tab on) and a shown row draws something: a mark, an Also color, an opacity under 100% or a width or height of its own. A row with a Look of its own counts as before. With no row shown, or the marks' row on nowhere, the page still goes Off.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PartTargetArrow styleChanges.handlePlateStyle targetArrowAlways`, read.)
- Players: the Cinema and Shoulder Cam profiles set targetArrowAlways and Ultra responsive nameplates ticks the rows' Show: on those, Nameplates now stays On (as before 952d39f4). Migrations.lua:1537 still writes the dead plate*PartTargetArrow keys once (Pure Cinema): harmless, now unread here too.
- Other features: ns.SettleStyleToGame's callers (login once on the update, a profile loaded or reset, The game's theme, a page's Default, the welcome window's Cinematic layout off). The welcome layout off: welcomeforever.lua's old checks hold.
- Other addons: none.
- Tests that encode it: Tools/offline/stylegameoffmatrix.lua's "look=game" cells for handlePlateStyle on path=update and path=themegame run on the Cinema profile, whose base shows your target's arrow Always: pinned Off, they now read On (see Expectations changed).

## States (the matrix)
The marks' Always on/off, a Show in tick (none, Tar enemy, Open world), the rows (as a new install has them: none shown; your target's row shown; all shown drawing nothing; that with your target's Opacity 50%, Width 80% or bar in its Also color), the Nameplates page's Style tab on/off, a row with a Look of its own or none. The plates otherwise at the game's look, the page on, then the settle.
Test: Tools/offline/stylegameplatemarksmatrix.lua forever
Test: Tools/offline/stylegameplatemarksmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-game-off-plate-marks | always=on tab=on look=none | switch=off | switch=on |
| style-game-off-plate-marks | tick=enemy tab=on look=none | switch=off | switch=on |
| style-game-off-plate-marks | tick=world tab=on look=none | switch=off | switch=on |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/stylegameoffmatrix.lua | page=handlePlateStyle look=game path=update, path=themegame (both clients) | switch=off dressed=no | switch=on dressed=no (the Cinema profile's target arrow, Always, is drawn by the page) | the user 2026-12-10: "yes, OK the target arrow expectation change" |
| Tools/offline/stylegameoffmatrix.lua | page=handlePlateStyle look=game path=pointbuiltin (added by 7910e727), path=styleoff (added by 812ef9ca) (both clients) | switch=off dressed=no | switch=on dressed=no (the same: Cinema's target arrow) | the user 2026-12-10: "Yes, OK both" |

## Risk
low: only players with plates otherwise at the game's look and a Smart row shown through the marks' Show in row; they keep Nameplates On, as before 952d39f4. Not proven offline: the arrow drawn on a real plate after the login settle (the stand-in has no plates); a row with a Look of its own still counts with the marks shown nowhere (kept as it was, not judged here).
Cost: SettleStyleToGame's callers only (login, profile load, theme pick, Default): a dozen rows' few settings, instead of a walk over every saved setting (~8000 keys). No garbage.
