# Nameplate style: given back at logout (fix card)
Fix: the game's nameplate Style picked on the Style hub stayed in the game's saved settings after logout, so a player who took Cinematic out kept our style
Found by: audit 2026-12-10 (the nameplate respect-holds plan)
Code: Core.lua: the PLAYER_LOGOUT handler, RestoreEverything; Style/PlateHealthStyle.lua: ns.ReleaseStyleHolds
Clients: both
Base: b5bb7995

## Before / after
- Before: with a Nameplate style picked, logging out left that style in the game's own saved settings. Turning Cinematic off (or removing it) kept our style, and the game's Options showed it as theirs.
- After: logging out puts the player's own style back, so the game always saves theirs. The next login takes ours again while it's still picked. /cine stop already gave it back and still does.

## Who relies on the old behavior
- Players: none rely on ours staying after logout; with Cinematic loaded, the next login takes the pick again.
- Other features: Held Game Settings page (GameSettingsPage.lua) lists the hold: unchanged while playing.
- Other addons: none (Support/: 0 hits).
- Tests that encode it: Tools/offline/resumematrix.lua (stop and resume, no logout read: unchanged), Tools/offline/gamesettingsedit.lua (no logout: unchanged).

## States (the matrix)
Nameplate style picked or The game's; the Style hub on or off; then a logout, a /cine stop or neither.
Test: Tools/offline/platestylelogoutmatrix.lua forever
Test: Tools/offline/platestylelogoutmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-style-logout | style=picked hub=on then=logout | ours | yours |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: players with a Nameplate style picked, at each logout. Not proven offline: whether a setting written at logout is saved by the game (no engine rule proves it; the in-game run checks the game's saved file after a /reload), and a logout in a fight (plate settings can't change then: the login sweep puts it back as before).
