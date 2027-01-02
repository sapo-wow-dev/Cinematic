# Units: a hidden ID is no proof of "not a player" (fix card)
Fix: enemy players (and some friends) whose ID the game hides were colored, sorted and read as NPCs (B363)
Found by: the user 2027-01-02, from the tooltip's "a secret value was skipped" note
Code: Core.lua: ns.IsPlayerUnit (new); Plates/PlateParts.lua: TintUnit, PaintGameFriend, ColourBy, PlateKinds.Unit; Effects.lua: PlateKind; Plates/PlateGuild.lua: IsPlayer; UI/TooltipParts.lua: IsPlayerUnit
Clients: both
Base: e332e5d9^

## Before / after
- Before: in battlegrounds an enemy player's nameplate took the Hostile NPCs color, and a friend with a hidden ID the Friendly NPCs one; a class-colored name or mark fell back to red, yellow or green. A friend just buffed, ID hidden, counted as a minion (plate rows) or an NPC (guild line, tooltip). Every mob's tooltip in a dungeon logged a note once a session.
- After: they're told as players. The note comes only when nothing about the unit can be read.

## Who relies on the old behavior
- Players: none of their settings change. Someone who set Hostile NPCs' color and not Enemy Players' sees enemy players go back to the game's color in battlegrounds, as everywhere else.
- Other features: every caller of ns.PlateKind, ns.PlateUnitKind, ns.TargetPlateColour and ns.TargetArrowColour; the answers for a readable ID are the same.
- Other addons: none (Support/ has no hit).
- Tests that encode it: eventunitsecret.lua 14b (a hidden GUID logged a note whatever else was readable).

## States (the matrix)
Each place, each kind of unit (player, pet and NPC by side, a friend just buffed), its ID readable, hidden, or hidden with every other answer hidden too.
Test: Tools/offline/playerunitmatrix.lua forever
Test: Tools/offline/playerunitmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| playerunit | place=kindcolor id=hidden unit=enemyplayer | hostileNpcs | enemyPlayers |
| playerunit | place=kindcolor id=hidden unit=friend | friendlyNpcs | friendlyPlayers |
| playerunit | place=kindcolor id=hidden unit=buffedfriend | friendlyNpcs | friendlyPlayers |
| playerunit | place=rows id=hidden unit=buffedfriend | EnemyMinions | Friends |
| playerunit | place=nametint id=hidden unit=enemyplayer | true | false |
| playerunit | place=nametint id=hidden unit=friend | true | false |
| playerunit | place=nametint id=hidden unit=buffedfriend | true | false |
| playerunit | place=classcolor id=hidden unit=enemyplayer | reaction | class |
| playerunit | place=classcolor id=hidden unit=friend | reaction | class |
| playerunit | place=classcolor id=hidden unit=buffedfriend | reaction | class |
| playerunit | client=forever place=gamefriend id=hidden unit=enemyplayer | no | painted |
| playerunit | client=forever place=gamefriend id=hidden unit=friend | no | painted |
| playerunit | client=forever place=gamefriend id=hidden unit=buffedfriend | no | painted |
| playerunit | place=guildline id=hidden unit=buffedfriend | npc | player |
| playerunit | place=tooltip id=hidden unit=buffedfriend | not+note | player |
| playerunit | place=tooltip id=hidden unit=enemypet | not+note | not |
| playerunit | place=tooltip id=hidden unit=friendpet | not+note | not |
| playerunit | place=tooltip id=hidden unit=hostile | not+note | not |
| playerunit | place=tooltip id=hidden unit=neutral | not+note | not |
| playerunit | place=tooltip id=hidden unit=friendly | not+note | not |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/eventunitsecret.lua | 11: "Tooltip player unit" logged its skip | logged with only the GUID hidden | logged only with nothing readable | 2027-01-02: the plan said "The note is then logged only when the answer really isn't known"; the user: "Build the full fix" |

## Risk
low: in battlegrounds, enemy players take their own color where Nameplate Style's colors are set. Not proven offline: that UnitIsPlayer
reads plain there on an enemy player (the API docs give it no secret return; seen plain on dungeon mobs), and a friend's pet just buffed
(UnitIsFriend may say no there too; UnitIsOtherPlayersPet is asked for it).
