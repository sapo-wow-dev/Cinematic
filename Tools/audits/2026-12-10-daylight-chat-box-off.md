# Style: DaylightUI's chat with its Addon Support box off leaves our bubbles alone (fix card)
Fix: with DaylightUI_Chat on for the character but its box unticked on the Addons page, the Chat Bubble Style page was still left out and our bubble look still stood aside for DaylightUI's
Found by: checkup 2026-12-10 (the same gap as the TRP3 row, card 2026-12-10-trp3-row-box-off.md)
Code: Support/DaylightUI.lua: the DaylightUI_Chat block (SupportOn, new: the page's gone fn and the bubbles style yield ask the box)
Clients: both
Base: 02a2f749

## Before / after
- Before: `if ns.AddonWillLoad("DaylightUI_Chat")` runs as our files load, before CinematicDB is in, so the box reads "not off"; the page-gone fn answered true and the yield followed DaylightUI's own toggle, box or not.
- After: the block is still made only when DaylightUI_Chat will load (noaddons.lua: nothing registered without it). Its two fns ask the box when they're asked (the page is made, the look asked, once the saved settings are in): unticked, the page is made and our look follows its own switch, as with no DaylightUI. Ticked: as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs AddPageGone AddStyleYield bubblesStyle`, read every hit.)
- Players: those with DaylightUI's chat on and its box unticked: the Chat Bubble Style page comes back and our bubble look applies (over DaylightUI's own bubbles if its toggle is on: the box says Cinematic's support for it is off).
- Other features: Options.lua 11635, Style/BubbleStyle.lua, Style/GeneralStyle.lua, Style/StylePages.lua 1002 (ns.PageGone), ns.StyleOn through ns.StyleSwitchYielded: unchanged code, new answers with the box off.
- Tests that encode it: Tools/offline/dlbubblesmatrix.lua (box ticked by default: unchanged), noaddons.lua (unchanged).

## States (the matrix)
The box ticked / unticked (in the saved settings as the game gives them) x DaylightUI loaded or not yet x its Chat bubbles toggle unread / on / off x our page's switch on / off x client.
Retired 2026-12-27 with the Chat Bubbles page (aacbf61f): Tools/offline/dlboxmatrix.lua forever unticked
Retired 2026-12-27 with the Chat Bubbles page (aacbf61f): Tools/offline/dlboxmatrix.lua retail unticked
Retired 2026-12-27 with the Chat Bubbles page (aacbf61f): Tools/offline/dlbubblesmatrix.lua forever
Retired 2026-12-27 with the Chat Bubbles page (aacbf61f): Tools/offline/dlbubblesmatrix.lua retail
(Box ticked is one load each: run plainly, `run.py Tools/offline/dlboxmatrix.lua <client> ticked`, pins all PASS, 0 changed against the base: the kit wants every declared cell changed in each Test: run.)

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| dl-box | box=unticked page=on | * | look=on page=made |
| dl-box | box=unticked page=off | * | look=off page=made |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with DaylightUI's chat on and its box unticked. Not proven offline: whether anything asks ns.PageGone("Bubble Style") before our ADDON_LOADED (then the box can't be read yet and the answer is the old one, gone); a page made before a /reload keeps its answer till the next one (the box says so: "after a reload").
Performance: the bubbles style yield asks the box per ns.StyleOn("bubblesStyle"): one cached table read (OffAtLoad keeps the box's record after its first read). The page-gone fn: per page build.
