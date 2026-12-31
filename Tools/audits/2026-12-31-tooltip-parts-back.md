# Mouse button 4 goes back inside Tooltips' Parts (fix card)
Fix: button 4 in Parts, or a view of it, left the page
Found by: release review (v2.1.82's, 2026-12-30)
Code: UI/PageBack.lua: ns.OnPageInnerBack, ns.SettingsPageBack; UI/ShowMouse.lua: PartsView
Clients: both
Base: c30b1389

## Before / after
- Before: the page before.
- After: what its < does: the view, then Parts, then the page's lines, then the page before.

## Who relies on the old behavior
- Players: one or two more presses from Parts, as on the Style page.
- Other features: the Style page's own way back is asked first, as before.
- Other addons: none found.
- Tests that encode it: none: pageback's others kept.

## States (the matrix)
The view, and the press: once, twice, in a fight, after leaving.
Test: Tools/offline/pageback.lua forever
Test: Tools/offline/pageback.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tooltip-parts-back | view=parts press=once | * | Tooltips, lines |
| tooltip-parts-back | view=parts press=twice | * | Letterbox |
| tooltip-parts-back | view=level press=once | * | Tooltips, parts |
| tooltip-parts-back | view=level press=twice | * | Tooltips, lines |
| tooltip-parts-back | view=type press=once | * | Tooltips, parts |
| tooltip-parts-back | view=type press=twice | * | Tooltips, lines |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: settings only, never in a fight.
Cost: one call a press.
