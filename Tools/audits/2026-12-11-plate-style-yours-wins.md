# Nameplate style: your change in the game's Options turns ours to The game's (fix card)
Fix: after the player changed the nameplate Style in the game's own Options, our Nameplate style still showed the old pick though it no longer held
Found by: audit 2026-12-10 (the nameplate respect-holds plan)
Code: Core.lua: CheckHeldCVar (a set's onPlayerChange); Style/PlateHealthStyle.lua: TurnToGames, STYLE_SET.onPlayerChange
Clients: both
Base: 96d5b614

## Before / after
- Before: you changed Style in the game's Options while ours held: yours won, but our Nameplate style kept showing our pick.
- After: yours wins and our Nameplate style turns to The game's, so our menu says what's true.

## Who relies on the old behavior
- Players: none: the old pick no longer did anything.
- Other features: every hold with playerWins gets the new onPlayerChange hook; only the Style pages' sets set one.
- Other addons: none.
- Tests that encode it: Tools/offline/cvarholdersmatrix.lua (sets without the hook: unchanged), Tools/offline/gamesettingsedit.lua.

## States (the matrix)
Nameplate style picked or The game's; your change in the game's Options or none; read now or after a logout and the next login.
Test: Tools/offline/platestyleyoursmatrix.lua forever
Test: Tools/offline/platestyleyoursmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-style-yours | style=picked change=yours | setting=picked game=changed | setting=game game=changed |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only after a player changes the setting in the game's Options while ours holds. Not proven offline: whether the game writes the setting itself at login (that would read as your change and turn ours to The game's wrongly); the in-game run checks it.
