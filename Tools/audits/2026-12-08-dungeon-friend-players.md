# Nameplates: out of CineMode, dungeons and raids no longer hold friendly player plates on (fix card)
Fix: in a dungeon or raid out of CineMode, the Friends row's hidden dungeons column (plateInInstancesFriends, default ticked, not in the menu) held every friendly player's plate on, though Friendly plates in dungeons and raids said Friendly players Hidden
Found by: player case 2026-12-08 (Forever, v2.1.39, "My Cinema"); proven in game, runs q0a7a, qb8d4, q5bed
Code: Effects.lua: ns.plates.FriendPlayersHere
Clients: both
Base: HEAD

## Before / after
- Before: grouped (or not) in a dungeon or raid with CineMode off, every friendly player's nameplate showed, Hidden or not.
- After: there, out of CineMode, Cinematic holds nothing: your own game setting decides, as for pets. In CineMode, unchanged: as Friendly plates in dungeons and raids says.

## Who relies on the old behavior
- Players: nobody chose it: the column isn't in the menu (Options.lua INSTANCE_LOCKED), and its default is ticked.
- Other features: UpdatePlates' FRIEND_PLAYER_CVARS (the only caller in play); CineMode's locked sets (UpdateLockedPlates) unchanged; the open world and other places' columns unchanged.
- Other addons: none.
- Tests that encode it: owncvarslogin.lua pin 6 (a dungeon's column held them on out of CineMode): changed, see below.

## States (the matrix)
Place (open world / dungeon, tab on), CineMode on/off, Friendly players Hidden or shown, the row (Group members / Friends), its Names column, its Nameplates column, in a group or not.
Test: Tools/offline/friendplayersmatrix.lua forever
Test: Tools/offline/friendplayersmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| friend-players | place=instances cine=off | here=on | here=off |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/owncvarslogin.lua | 6 in a dungeon, its column ticked, out of CineMode | held on | not held, yours (a battleground's column now pins "held on only there") | the support session's task: "if it pins the old behavior, update the pin and say so" |

## Risk
low: one comparison in an existing check, run as the place or settings change (out of fights). Not proven offline: the game's own setting coming back in a real dungeon (Dev/DungeonPlatesTest.lua step 9, needs a dungeon).
