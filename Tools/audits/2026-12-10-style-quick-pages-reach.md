# Style: General's quick settings turn on only the pages they reach (fix card)
Fix: a General quick setting changed turned every page a theme dresses on, the Nameplates with Plates unticked on the Pages tab and the Minimap too
Found by: checkup 2026-12-10 (952d39f4's review)
Code: Style/StyleThemes.lua: PagesOn (from ns.ThemeQuickField, ns.ThemeSmallFontField, ns.ThemeTitleFontField)
Clients: both
Base: 30772cd8

## Before / after
- Before: changing a quick setting on the General page (text, title or small names font, bar texture, panel, bar or button shape) turned on every page a theme dresses, whatever the Pages tab said: with Plates unticked there, Nameplates came on (952d39f4 added it and the Minimap to that list), with Frames unticked the unit frames' pages, and so on. The Minimap page came on too, though nothing on it follows these settings (only a theme's ring and panel color).
- After: only the pages whose part is ticked on the Pages tab come on, as a theme pick does, and the Minimap page is left as it is.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PagesOn ThemeQuickField ThemeSmallFontField ThemeTitleFontField`, read.)
- Players: those who change a quick setting with a part unticked on the Pages tab: that part's pages no longer switch on (they didn't want the theme there). A player who wants the Minimap on turns its page on (a theme pick still does).
- Other features: General page (GeneralStyle.lua) and the Style Studio's General band (Studio/Frames/GeneralBand.lua) call the fields; nothing reads PagesOn's result. Migrations' stylePagesOnV1 and Welcome's LayoutPagesOn are other functions.
- Other addons: none.
- Tests that encode it: none (no offline or Dev test sets a quick setting and reads the switches).

## States (the matrix)
Each page a theme dresses (SWITCHES), off to start; its part on the Pages tab reached or not; the quick setting changed (text font, small names font, title font: each calls PagesOn).
Test: Tools/offline/stylequickpagesmatrix.lua forever
Test: Tools/offline/stylequickpagesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-quick-pages | reach=off | switch=on | switch=off |
| style-quick-pages | page=minimapStyle reach=on | switch=on | switch=off |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a player who changes a quick setting with a part unticked on the Pages tab, or expected the Minimap page on from it. Nothing drawn changes for a page left off at the game's look. Not proven offline: the General page's and the Studio's rows drawn after the change (they read the switches as before).
Cost: on a quick setting's change only (a click): one part lookup per page (kept by ThemePartOf). No garbage.
