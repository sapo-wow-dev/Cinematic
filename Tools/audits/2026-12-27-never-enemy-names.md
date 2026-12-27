# Names: Enemy players on Never hides unflagged ones too (fix card)
Fix: with Enemy players' names on Never and their nameplates on, an enemy who isn't PvP flagged kept the game's blue name
Found by: player case, 2026-12-27 (bug B224; run q7b76)
Code: Effects.lua: ns.UpdateCVars
Clients: both
Base: HEAD

## Before / after
- Before: the game's enemy player names stayed on while enemy players' nameplates were up, whatever the Names row said.
- After: they go off where the Names row hides them, in CineMode outside dungeons and raids.

## Who relies on the old behavior
- Players: with the row hidden and the nameplates on, flagged enemies past nameplate range (about 60 yards) had a name; none now (the user's OK, 2026-12-27: "far-away flagged enemies lose their names too"). No saved setting changes.
- Other features: health bars' names are held on by "All plates on" (nameplateForceShowUnitName); in dungeons and raids, where it isn't, nothing changes.
- Other addons: none.
- Tests that encode it: namescalmtimer (ns.plates.NamesOnPlates itself, unchanged).

## States (the matrix)
Row (never, always, in fights) x its nameplates x the Nameplates page's switch x CineMode x place x fight, for enemy players, their
minions and friendly players.
Test: Tools/offline/nevernamesmatrix.lua forever
Test: Tools/offline/nevernamesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| never-names | kind=Enemies plates=always page=on cine=on place=world | left | off |
| never-names | kind=Enemies plates=always page=on cine=on place=BGs | left | off |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: everyone hiding enemy player names with their nameplates on. Pinned by 432 cells a client. In game only: the name gone from a
real unflagged enemy, and a flagged one's bar keeping its name (/cine debug enemyyellow never).
