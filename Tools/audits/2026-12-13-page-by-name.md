# Settings: a page opened by name lands on that page with the window already open (fix card)
Fix: with the settings open on another page, a link, favorite or search result opened its icon's first tab, not the page asked for
Found by: the in-game prerelease sweep, 2026-12-13 ("page didn't show" on about 30 pages, both clients)
Code: Options.lua: HubTab
Clients: both
Base: 36409c22

## Before / after
- Before: settings open on Cameras, a link to Minimap Style opened the Minimap's first tab. Since v2.1.52 (a line in the left list opens its first tab).
- After: it opens Minimap Style. A line clicked in the left list still opens its first tab.

## Who relies on the old behavior
- Players: nobody; 52bb78dd fixed the same for a closed window.
- Other features: every ns.OpenOptions / ns.ShowHubPage call by name; each means that page.
- Other addons: none.
- Tests that encode it: hublasttab.lua and hubcards.lua pin the left list's first tab, kept.

## States (the matrix)
The window closed, open elsewhere, or on the page's own line; then its line clicked a moment later, or not; eight pages (first tabs, looks, pages under another's icon).
Test: Tools/offline/pagebynamematrix.lua forever
Test: Tools/offline/pagebynamematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| page-by-name | window=elsewhere then=none page=Action_Style | another page | asked page |
| page-by-name | window=elsewhere then=none page=Error_Messages | another page | asked page |
| page-by-name | window=elsewhere then=none page=Minimap_Style | another page | asked page |
| page-by-name | window=elsewhere then=none page=Nameplate_Style | another page | asked page |
| page-by-name | window=elsewhere then=none page=Tooltips | another page | asked page |
| page-by-name | window=elsewhere then=none page=Vitals_Style | another page | asked page |
| page-by-name | window=elsewhere then=none page=Weather_Style | another page | asked page |
| page-by-name | window=first then=none page=Error_Messages | another page | asked page |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: two fields set per page opened by name. Not proven offline: the game's own settings window (the Menu Lab's stand-in shows all pages); the next prerelease sweep does.
