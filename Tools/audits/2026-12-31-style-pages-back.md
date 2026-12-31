# Mouse button 4 goes back inside the Style pages (fix card)
Fix: button 4 in a view of a Style page left the page
Found by: v2.1.82's cleanup, 2026-12-31 (beside B326, card 2026-12-31-tooltip-parts-back)
Code: Style/RowKit.lua: K.Keys (every page on it: Action Bar, Minimap, Chat, Personal, Tooltip, Unit, Cast, Raid, Name Style, Cooldown Manager, Combat Text, Text on You); Plates/PlatePage.lua: MakeBody (Nameplate Style hears its own keys)
Clients: both
Base: 17ef1190

## Before / after
- Before: the page before.
- After: what its Esc and "<" do: one view back at a time, then the page before. A list open on the page closes with it.

## Who relies on the old behavior
- Players: a press more from a view, two from a view's More, as on the Style and Tooltips pages.
- Other features: the Style page's own way back (ns.PageInnerBack) is asked first, as before; Tooltips' Parts is another page.
- Other addons: none found.
- Tests that encode it: none: pageback's others, stylepage's kept.

## States (the matrix)
The page and its view (its first, one opened from it, one opened from there), and the press: once, twice, with a list
open, Esc in its place, in a fight, after leaving the page.
Test: Tools/offline/pageback.lua forever
Test: Tools/offline/pageback.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-pages-back | at=action.inner press=once | Letterbox | its first view |
| style-pages-back | at=action.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | at=action.inner press=list-open | Letterbox | its first view |
| style-pages-back | at=minimap.inner press=once | Letterbox | its first view |
| style-pages-back | at=minimap.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | at=minimap.inner press=list-open | Letterbox | its first view |
| style-pages-back | at=chat.inner press=once | Letterbox | its first view |
| style-pages-back | at=chat.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | at=chat.inner press=list-open | Letterbox | its first view |
| style-pages-back | at=personal.inner press=once | Letterbox | its first view |
| style-pages-back | at=personal.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | at=personal.inner press=list-open | Letterbox | its first view |
| style-pages-back | at=tooltip.inner press=once | Letterbox | its first view |
| style-pages-back | at=tooltip.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | at=tooltip.inner press=list-open | Letterbox | its first view |
| style-pages-back | at=tooltip.deeper press=once | Letterbox | its inner view |
| style-pages-back | at=tooltip.deeper press=twice | Heal Vision | its first view |
| style-pages-back | at=tooltip.deeper press=list-open | Letterbox | its inner view |
| style-pages-back | at=unit.inner press=once | Letterbox | its first view |
| style-pages-back | at=unit.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | at=unit.inner press=list-open | Letterbox | its first view |
| style-pages-back | at=unit.deeper press=once | Letterbox | its inner view |
| style-pages-back | at=unit.deeper press=twice | Heal Vision | its first view |
| style-pages-back | at=unit.deeper press=list-open | Letterbox | its inner view |
| style-pages-back | at=cast.inner press=once | Letterbox | its first view |
| style-pages-back | at=cast.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | at=cast.inner press=list-open | Letterbox | its first view |
| style-pages-back | at=cast.deeper press=once | Letterbox | its inner view |
| style-pages-back | at=cast.deeper press=twice | Heal Vision | its first view |
| style-pages-back | at=cast.deeper press=list-open | Letterbox | its inner view |
| style-pages-back | at=raid.inner press=once | Letterbox | its first view |
| style-pages-back | at=raid.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | at=raid.inner press=list-open | Letterbox | its first view |
| style-pages-back | at=raid.deeper press=once | Letterbox | its inner view |
| style-pages-back | at=raid.deeper press=twice | Heal Vision | its first view |
| style-pages-back | at=raid.deeper press=list-open | Letterbox | its inner view |
| style-pages-back | at=names.inner press=once | Letterbox | its first view |
| style-pages-back | at=names.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | at=names.inner press=list-open | Letterbox | its first view |
| style-pages-back | at=names.deeper press=once | Letterbox | its inner view |
| style-pages-back | at=names.deeper press=twice | Heal Vision | its first view |
| style-pages-back | at=names.deeper press=list-open | Letterbox | its inner view |
| style-pages-back | at=cooldown.inner press=once | Letterbox | its first view |
| style-pages-back | at=cooldown.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | at=cooldown.inner press=list-open | Letterbox | its first view |
| style-pages-back | at=cooldown.deeper press=once | Letterbox | its inner view |
| style-pages-back | at=cooldown.deeper press=twice | Heal Vision | its first view |
| style-pages-back | at=cooldown.deeper press=list-open | Letterbox | its inner view |
| style-pages-back | at=combattext.inner press=once | Letterbox | its first view |
| style-pages-back | at=combattext.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | at=combattext.inner press=list-open | Letterbox | its first view |
| style-pages-back | at=combattext.deeper press=once | Letterbox | its inner view |
| style-pages-back | at=combattext.deeper press=twice | Heal Vision | its first view |
| style-pages-back | at=combattext.deeper press=list-open | Letterbox | its inner view |
| style-pages-back | client=forever at=selftext.inner press=once | Letterbox | its first view |
| style-pages-back | client=forever at=selftext.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | client=forever at=selftext.inner press=list-open | Letterbox | its first view |
| style-pages-back | client=forever at=selftext.deeper press=once | Letterbox | its inner view |
| style-pages-back | client=forever at=selftext.deeper press=twice | Heal Vision | its first view |
| style-pages-back | client=forever at=selftext.deeper press=list-open | Letterbox | its inner view |
| style-pages-back | at=plates.inner press=once | Letterbox | its first view |
| style-pages-back | at=plates.inner press=twice | Heal Vision | Letterbox |
| style-pages-back | at=plates.inner press=list-open | Letterbox | its first view |
| style-pages-back | at=plates.deeper press=once | Letterbox | its inner view |
| style-pages-back | at=plates.deeper press=twice | Heal Vision | its first view |
| style-pages-back | at=plates.deeper press=list-open | Letterbox | its inner view |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: settings only, never in a fight. Not proven offline: the game's own order of the press between an open list and the
page (either order gives the same: the list closed, one view back).
Cost: one closure a page; a press of button 4 asks each page made this session, one IsVisible each.
