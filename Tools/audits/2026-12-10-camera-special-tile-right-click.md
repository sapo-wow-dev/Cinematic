# Camera: the Special Cams' tiles open their page on a left click only (fix card)
Fix: the Shoulder Cam and Skyriding Cam tiles on Camera > General (4d28796a) opened their page on a right click too; the camera tiles next to them use a right click for their menu
Found by: checkup 2026-12-10 (4d28796a)
Code: Camera/CameraManager.lua: LayoutGrid, the Special Cams' tile click
Clients: both
Base: 15d40282

## Before / after
- Before: a right click on the Shoulder Cam (or Skyriding Cam) tile opened its page, as a left click.
- After: a left click opens its page; a right click does nothing (no menu on these tiles).

## Who relies on the old behavior
(`python -I Tools/audit.py refs specialTiles OpenOptions RegisterForClicks`, read the hits in Camera/ and Tools/offline/.)
- Players: nobody relies on a right click opening the page; the tooltip says "Click to open its page."
- Other features: Tile() is shared with the camera tiles (their right click opens their menu): untouched, only the Special Cams' click function checks the button.
- Other addons: none.
- Tests that encode it: Tools/offline/hubcards.lua "each tile opens its page" clicks with LeftButton: unchanged, passes. New check: a right click opens no page.

## States (the matrix)
The click reads one state, the button (left or right), for each tile (Skyriding Cam: retail only). A small matrix; hubcards.lua also clicks every shown tile with each button.
Test: Tools/offline/specialtileclickmatrix.lua forever
Test: Tools/offline/specialtileclickmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| special-tile-click | tile=Shoulder Cam button=RightButton | Shoulder Cam | none |
| special-tile-click | client=retail tile=Skyriding Cam button=RightButton | Skyriding Cam | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a right click on a Special Cams tile. Pinned: the left click opens each page, both clients (hubcards.lua). Not proven offline: the real tile's click in game (the stand-in calls OnClick with the button as the game does).
Performance: per click, one compare; nothing per frame.
