# CineMode keeps enemy nameplates on in dungeons and raids too (fix card)
Fix: with enemy nameplates off in the game's own settings (WoW Forever's default), CineMode showed no enemy nameplate in a dungeon or raid, whatever the Nameplates page says.
Found by: the user, 2026-12-12 (queue run qeef9, The Hall of Thanes: "not seeing anything in this dungeon which is concerning"). OK'd 2026-12-12: "Yes, make the fix"
Code: Effects.lua: ns.plates.ENEMY_CVARS, ns.EnemyPlatesForcedHere, ns.UpdatePlates, ns.plates.LetGoForFight, ReleasePlates, UpdatePlateClicks, ns.PlateShownAnyway
Clients: both
Base: c0960a59866ce86552eda1dbd2fb7e3bb0c690df

## Before / after
- Before: "All plates on" is let go in dungeons and raids because friendly plates are locked there. The enemy settings went back to yours with it: off, no enemy plate, not even your target's, in or out of a fight.
- After: in CineMode there, the enemy settings alone are held on (enemy players, NPCs, neutral, minor, minions, pets, guardians, totems); the Nameplates page's rows fade them, as outside. Yours come back as CineMode ends. Friendly settings: not in the set.
- With every plate faded out, "Plates off" still switches them off on top, as before, and ours are on again before the fight's lockdown.
- A changed one (the nameplate key, the options) comes back on, as in the open world (2026-12-12-friend-plates-retake.md).
- The enemy side's clicks, out of fights: only while an enemy plate may show, as in the open world (plus the Enemies nearby row, which that check leaves out). Invisible plates would take clicks otherwise.

## Who relies on the old behavior
- Players with enemy nameplates off in the game's settings on purpose: they now get the Nameplates page's rows there, as they already do outside. Keep yours on the Game Settings page still wins.
- nameplateShowAll (default 1) and nameplateForceShowUnitName: not held, they work on friendly plates too. With nameplateShowAll 0, enemy plates there show in fights only, as before.
- Quest Vision (ns.PlateShownAnyway): an enemy kind counts as shown there now.
- Tests that encode it: below.

## States (the matrix)
The place, yours on or off, CineMode, a fight, a fight CineMode leaves for, rows kept or not, the friendly choice there, crossing in and out, the master switch off.
Test: Tools/offline/dungeonenemymatrix.lua forever
Test: Tools/offline/dungeonenemymatrix.lua retail
Test: Tools/offline/friendretakematrix.lua forever
Test: Tools/offline/friendretakematrix.lua retail

## Meant to change
Only enemy settings in a dungeon, or crossing into one. No dungeon-friends cell.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| dungeon-enemies | own=off place=dungeon | * | * |
| dungeon-enemies | own=off place=world way=cross | * | * |
| dungeon-enemies | own=on rows=kept place=dungeon way=key | out 111, cine 111, mid 011, end 011 | out 111, cine 111, mid 111, end 011 |
| plates-writers | set=enemies place=dungeon keep=no | * | * |
| plates-keys | place=dungeon | * | * |
| plates-keys | place=hidden | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/friendretakematrix.lua | enemy plates in a dungeon, CineMode on | not held: yours, a change stays | held on, as in the open world | the fix itself, 2026-12-12: "Yes, make the fix" |
| Tools/offline/dungeonenemymatrix.lua | rows after a fight in a dungeon, rows none (dungeon-enemies way=fight, dungeon-friends way=fight, both clients) | after = mid: the faded plates stayed switched on | after = what the place holds (as way=fightexit). Stale since 35d028d3 (Respect Blizzard setting, in v2.1.60): the pin predates it, and the test now runs with Respect Blizzard setting off, as for players who had Cinematic before it | the user's OK 2026-12-17 (as the test's comment says) |

## Risk
medium: every player in CineMode in a dungeon or raid with enemy nameplates off in the game. In game (q7589, The Hall of Thanes, Forever): the target's plate up, yours back after. Not seen in game: a fight there, raids, retail.
Seen on the way, not changed: with no row keeping any plate, plates stay switched on (faded) after a fight in a dungeon; friendly plates a dungeon hides stay off through a fight CineMode leaves for.
