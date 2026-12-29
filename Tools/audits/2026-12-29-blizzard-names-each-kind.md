# Nameplates & Names: Blizzard's names in CineMode, a switch a kind (fix card)
Fix: one switch for friendly players alone, named as if for all players, is now a list of five in the game's words
Found by: the user, 2026-12-29 ("feels like we should show all the choices the game has"; the place: "Above the gold box")
Code: Effects.lua: ns.HeadNamesHidden, ns.UpdateCVars; UI/ShowHeads.lua: + More; Plates/NamePage.lua: HeadNames; Plates/NameSample.lua: ns.HeadNameShown
Clients: both
Base: 9ffa02a2

## Before / after
- Before: Hide Blizzard's player names on held UnitNameFriendlyPlayerName off in CineMode. Nothing did it for others.
- After: Blizzard's names in CineMode: NPC names, Friendly players, Minions, Enemy players, Minions, each on or off. All on to start.
- The switches read the other way round: off hides. The saved values are "hidden", so hidePlayerHeadNames (out in v2.1.80) keeps its meaning.

## Who relies on the old behavior
- Players: who had the old switch on have Friendly players off, the same hold. No other setting changes.
- Enemy players off: one with no PvP flag never gets a nameplate, so has no name at all (the tooltip says so).
- Dungeons and raids, a row's tab off, the Names page off: the game's names, as before.
- Name Style's copy: the kind in its picture, not friendly players always.

## States (the matrix)
Kind x its row x its nameplates x the Nameplates page's switch x CineMode x place x fight x its switch or every other kind's.
Test: Tools/offline/nevernamesmatrix.lua forever
Test: Tools/offline/nevernamesmatrix.lua retail
Test: Tools/offline/findrankmatrix.lua forever
Test: Tools/offline/findrankmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| never-names | cine=on place=world hide=yes | left | off |
| never-names | cine=on place=BGs hide=yes | left | off |
| findrank-top | query=hide_nameplates | Hide Blizzard's player names [Nameplates] | Size and distance, more > Hide delay [Name Style] |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/findrankmatrix.lua | hide nameplates | Hide Blizzard's player names | Size and distance, more > Hide delay (as before 2026-12-28) | the user 2026-12-29 |
| Tools/offline/namesizeuse.lua | Name Style's switch clicked | friendly players always, the picture goes to them | the kind in the picture, which stays | the user 2026-12-29 |

## Risk
low: all on by default. In game only: the four new kinds' names gone and back (/cine debug playernames hide).
