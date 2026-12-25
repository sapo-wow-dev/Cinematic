# Damage Vision: its look is on its own page, under Enable Visions (fix card)
Fix: its look was a Style page, so with Enable Style off the new one page's More would have been empty
Found by: the page's redesign (Tools/damage-vision-menu-plan.md)
Code: Style/StylePages.lua: ns.StyleOn; Core.lua: the pages' masters; Migrations.lua: damageTypesV1, ns.DamageTypesForImport
Clients: both
Base: HEAD

## Before / after
- Before: Damage Vision's look (bar, words, see-through) was a page of its own, off with Enable Style.
- After: it's under More on Damage Vision's page, off with Enable Visions, as Letterbox's, Weather's and Range Vision's are on theirs.

## Who relies on the old behavior
- Players: with Enable Style off they saw the plain look. The update turns `damageVisionLook` off for them (live, profiles, reset points, backups, older shared codes), so they still do.
- Other features: Studio's stage and Style > Pages' card open the Damage Vision page; the old page's name opens it too.
- Other addons: none.
- Tests that encode it: below.

## States (the matrix)
Style loaded or left out, Enable Style, the look's switch, Enable Visions, Visions Style, both clients.
Test: Tools/offline/visionlooksgatematrix.lua forever
Test: Tools/offline/visionlooksgatematrix.lua retail
Test: Tools/offline/stylepagegatematrix.lua forever
Test: Tools/offline/stylepagegatematrix.lua retail
Old saves: Tools/offline/damagetypes.lua, both clients.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| vision-looks-gate | vision=damage module=loaded styleGeneral=on look=on visions=off | * | * |
| vision-looks-gate | vision=damage module=loaded styleGeneral=off look=on visions=on | * | * |
| vision-looks-gate-retail | vision=damage module=loaded styleGeneral=on look=on visions=off | * | * |
| vision-looks-gate-retail | vision=damage module=loaded styleGeneral=off look=on visions=on | * | * |
| style-page-gate | load=all enableStyle=off key=damageVisionLook | off | on |
| style-page-gate | load=visions enableStyle=on key=damageVisionLook | on | off |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline: hubcards, modules, stylebacklinks, styletabs, unloadedtab | the look's page | Damage Vision Look | Damage Vision | 2026-12-25: "Approve both" |
| Tools/offline/visionpreviewgatematrix.lua | damage's preview | here | damagepage.lua | 2026-12-25: "Approve both" |
| Tools/offline: visionlooksgatematrix, stylepagegatematrix | damage's look | by Enable Style | by Enable Visions | 2026-12-25: "Approve both" |
| Dev: HealAurasTest, LoadPartsTest, StyleLinksTest, GatingTest | the old page, Enable Style's list | there | gone | 2026-12-25: "Approve both" |

## Risk
low: Enable Style turned off later no longer flattens this one look; its own switch does. Old saves pinned; seen in game on both clients (Tools/tests/damagetypes.md).
