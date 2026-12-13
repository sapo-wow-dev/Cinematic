# Names: shown with the Nameplates page off (fix card)
Fix: with Nameplates off, the Names page read on but names kept on plates never showed, since the Nameplates page's pass drew them.
Found by: the user, 2026-12-12 (screenshots: a target with no name, its row on Always)
Code: Effects.lua: ns.NamesAlone, ns.plates.AloneNow, ns.PlatesForcedHere, ns.PlateTabOff, ns.UpdatePlates, ReleasePlates, KindLevel, PlateAlpha, RefreshPlate, FriendWants, OffscreenWhy, the marker helpers; Migrations.lua: ns.NamesAloneKeep, ns.NamesAloneOffForImport; Profiles/Share.lua: ReadSharedProfile; Core.lua: DEFAULTS.namesAlone; Options.lua: the Names switch
Clients: both
Base: 8a7bdaa5

## Before / after
- Before: Nameplates off, Names on: in CineMode the Names page could only hide the game's names. A row on showed a name only if the game's own option was on; Group members, Recent allies, Mouseover names and service titles never showed.
- After: in CineMode, away from dungeons and raids, names show as the Names page says. Each plate's bar shows only where the game's own options show it. Nameplates rows, duels, quest mobs' plates, Heal Vision's and Emote Vision's plate holds stay off, as before.
- Existing players with Nameplates off and Names on: nothing changes. A saved mark (namesAlone = false: live settings, saved profiles, reset points, backups, deleted profiles, shared codes from before 20261214) holds the new names back; the Names page still hides the game's names in CineMode and Name Style stays, as in v2.1.55. Turning the Names page on (off and on, if it's on) lifts it. The user's choice at the checkup, 2026-12-12: "Change nothing". (It replaces turning Names off for them, which would have brought the game's names back and turned Name Style off.)
- For them the Names page says it: "Names don't show while Nameplates is off." with a Show names button, gone once pressed (the user, 2026-12-12: "Yes, add it"). Test: Tools/offline/namesaloneswitch.lua.
- Names or its last row switched off in a fight, names on their own: the plates stay held, no bars you have off, till the fight ends.

## Who relies on the old behavior
- Players: Nameplates off with Names on: kept as it was by the mark.
- Other features: Name Style (plates one size, Far names) now takes hold there too, as it does with Nameplates on.
- Other addons: none (Plater and AddonSupport only switch rows back on with Nameplates on, unchanged).
- Tests that encode it: farnamesgatematrix.lua, farnamesmatrix.lua (below).

## States (the matrix)
Nameplates on/off, Names on/off, a name row on / none / All names off / on but marked (from before), the game's enemy plates on/off, open world / dungeon, and: CineMode ending, a fight, CineMode ending in a fight, crossing into or out of a dungeon, Nameplates flipped, Names switched off, and Names or its row off in a fight.
Test: Tools/offline/namesalonematrix.lua forever
Test: Tools/offline/namesalonematrix.lua retail
Test: Tools/offline/farnamesgatematrix.lua forever
Test: Tools/offline/farnamesmatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| names-alone | plates=off names=on rows=target | * | * |
| names-alone | plates=on names=on rows=target place=world way=platesflip | * | * |
| far-names-gate | client=forever cine=on plates=off styleGeneral=on module=loaded nameStyle=on testOff=no | held=false min=0.8 | held=true min=1 |
| far-names-gate | client=forever cine=on plates=off styleGeneral=on module=loaded nameStyle=unset testOff=no | held=false min=0.8 | held=true min=1 |
| far-names-step | client=forever cine=on style=on plates=off place=outside fight=no | min=1 max=1 maxDist=10 minDist=10 held=false | min=1 max=1 maxDist=10 minDist=10 held=true |
| duel-plates-hold | page=off need=target | none | plates |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/farnamesgatematrix.lua | forever cine=on plates=off styleGeneral=on module=loaded nameStyle=on testOff=no | held=false min=0.8 | held=true min=1 | 2026-12-12, "Yes, both OK" |
| Tools/offline/farnamesgatematrix.lua | the same, nameStyle=unset | held=false min=0.8 | held=true min=1 | 2026-12-12, "Yes, both OK" |
| Tools/offline/farnamesmatrix.lua | forever cine=on style=on plates=off place=outside fight=no | held=false | held=true | 2026-12-12, "Yes, both OK" |

## Found, not changed
With Nameplates on, the Names page's switch off doesn't take names off the plates (NameKeptHere never asks handleNames). The reverse of this bug; it changes what players see, so it's the user's call.

## Risk
medium: new plates settings are held in CineMode for anyone with Nameplates off who turns Names on. Proven in game on Forever (runs q4ea1 and qa929, 2026-12-12): a bar hidden on a plate only held on for its name, a fight's start, your settings back after, the Show names button. Not proven: retail in game, and "Always show nameplates" off, where a target's own bar may show in the game out of fights and be hidden by us.
