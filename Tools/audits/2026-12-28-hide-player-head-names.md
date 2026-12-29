# Nameplates & Names: Hide Blizzard's player names (fix card)
Fix: an option, off to start: in CineMode friendly players without a nameplate show no name, in place of the game's blue one
Found by: player report, 2026-12-28 (colors and sizes reach only some players; run q2a54). The user: "Build the option. Off by default; players without a nameplate would show no name"
Code: Effects.lua: ns.UpdateCVars; UI/ShowHeads.lua: + More
Clients: both
Base: 1000df28

## Before / after
- Before: with Friendly players' names up, UnitNameFriendlyPlayerName stayed on, so players past plate range or the ~40 plate cap kept the game's name.
- After: the same, unless the new switch is on: then it's held off in CineMode outside dungeons and raids, and yours comes back after.

## Who relies on the old behavior
- Players: none change, it's off for everyone. On: close players over the cap have no name (the user's call).
- Dungeons and raids: friendly plates are locked there, so the game's names stay.
- The row's tab off, or the Names page off: the names are the game's, as before.
- Your target's name (UnitNameFocused) goes by its own row.

## States (the matrix)
Row x its nameplates x the Nameplates page's switch x CineMode x place x fight x the new switch, 864 cells a client.
Test: Tools/offline/nevernamesmatrix.lua forever
Test: Tools/offline/nevernamesmatrix.lua retail
Test: Tools/offline/findrankmatrix.lua forever
Test: Tools/offline/findrankmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| never-names | kind=Friends cine=on place=world hide=yes | left | off |
| never-names | kind=Friends cine=on place=BGs hide=yes | left | off |
| findrank-top | query=hide_nameplates | Size and distance, more > Hide delay [Name Style] | Hide Blizzard's player names [Nameplates] |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/findrankmatrix.lua | hide nameplates | Size and distance, more > Hide delay | Hide Blizzard's player names | the user 2026-12-28 |

## Risk
low: off by default. In game only: the blue names gone and ours still drawn (/cine debug playernames hide).
