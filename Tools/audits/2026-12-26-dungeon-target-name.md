# Your target's nameplate keeps its name in dungeons and raids, out of fights too (fix card)
Fix: in CineMode in a dungeon or raid, your target's nameplate was a bar with no name till a fight started
Found by: the user, 2026-12-26 (retail, Windrunner Spire, screenshots). OK'd 2026-12-26: "Build the fix. Target's name only"
Code: Effects.lua: the TargetInInstances set in CVAR_SETS, ns.UpdateCVars
Clients: both
Base: 703e3e2264bc6102e3dd8345e5a803fdc3f19162

## Before / after
- Before: the kind's names are held off out of fights, and "All plates on" (its nameplateForceShowUnitName) is let go
  in dungeons and raids, so the game named no enemy's plate there, your target's neither, whatever its Names row said.
- After: where the Target's Names row keeps the name, UnitNameFocused is held at 1 there. The game's plates go by it for
  your target alone. Yours comes back as CineMode ends, or as you leave.

## Who relies on the old behavior
- Players: none asked for a bar with no name; the Target Names row off (or its tab, or Names) still gives none.
- Other features: the Target set holds the same setting at 0 where the row doesn't keep the name: never both at once.
- Other addons: none known.
- Tests that encode it: none.
- A friendly unit you target there can show its name too (its plate is locked, the game's setting is one for all).
- Not covered (the user's choice, target only): enemy plates up by mouseover or Enemies nearby.

## States (the matrix)
The Respect Blizzard boxes, your own value, the Target Names row, the switches, the place, and a fight, crossing in or
out, Chat Cam's immersive, Allow outside CineMode.
Test: Tools/offline/dungeontargetnamematrix.lua forever
Test: Tools/offline/dungeontargetnamematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| dungeon-target-name | own=0 row=always switch=on place=dungeon | * | * |
| dungeon-target-name | own=0 row=always switch=platesoff place=dungeon | * | * |
| dungeon-target-name | own=0 row=always switch=on place=world way=cross | * | * |
| dungeon-target-name | own=0 row=always switch=platesoff place=world way=cross | * | * |
| dungeon-target-name | own=0 row=fights switch=on place=dungeon way=fight | * | * |
| dungeon-target-name | own=0 row=fights switch=platesoff place=dungeon way=fight | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more name setting, held only in CineMode in dungeons and raids. In game (q490e, retail,
Windrunner Spire): the target's plate named, yours back. Not seen in game: a fight with it held, a raid, Forever.
