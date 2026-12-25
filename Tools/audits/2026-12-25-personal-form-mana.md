# Personal Resources Style: a druid's second mana bar (fix card)
Fix: the page left a WoW Forever druid's second mana bar (up in a form) in the game's look under two styled bars
Found by: the user 2026-12-25, on the page's mock ("Yes, style it too")
Code: Style/PersonalStyle.lua: DressForm, PlaceForm; Migrations.lua: ns.PersonalFormForImport; Style/PersonalPage.lua: Write
Clients: forever (retail keeps that bar hidden: nothing there)
Base: HEAD

## Before / after
- Before: a druid in Cat or Bear Form on WoW Forever had health and energy or rage styled, and the mana bar under them in the game's look
- After: that bar takes the page's texture, mana color, power gradient and border too, with its own height and width

## Who relies on the old behavior
- Players: druids on WoW Forever with the page on. Theirs stays the game's (prdFormMana = false, live settings, profiles, reset points, backups, older codes) till they change something on the page; Undo of that change puts it back
- Other features: ns.MakePersonalPreview (theme gallery, ThemeShots, Studio's "prd") doesn't draw this bar: unchanged. Themes write prdTexture, prdBorder, prdHealthColor, prdManaColor, prdBack only
- Other addons: no Support file touches AlternatePowerBar
- Tests that encode it: none; prdfillmatrix and prdformfill are the power bar's and stay as they are

## States (the matrix)
Class, the page on, off or Style off, whose save (new, had the page on, changed it since), our look or the game's, a form change after, the page switched off after, the client.
Test: Tools/offline/prdformmatrix.lua forever
Test: Tools/offline/prdformmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| prd-form-mana | client=forever class=DRUID page=on save=new look=ours after=keep | * | fill=ours color=ours size=100x30 gap=3 |
| prd-form-mana | client=forever class=DRUID page=on save=changed look=ours after=keep | * | fill=ours color=ours size=100x30 gap=3 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: druids on WoW Forever with the page on only. The bar's real frame is a stand-in here; in game its height, fill, color and place were set in Cat Form out of a fight (personalstylepage form, run qeff8, 2026-12-25: 10 pass, not protected). Not proven: a form change in a fight.
