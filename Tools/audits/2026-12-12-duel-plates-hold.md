# Nameplates: friendly players' plates on only while something needs them (fix card)
Fix: in CineMode, Duel Vision saw no duels when nothing else had friendly players' plates on, and with it on those plates stayed on after whatever wanted them was done
Found by: Tools/offline/switchreload.lua (a switch against a fresh login), 2026-12-12
Code: Effects.lua: ns.UpdatePlates (duels.needsPlates, what FRIEND_BODY_CVARS and FRIEND_PLAYER_CVARS are asked for)
Clients: both
Base: aaba0a6e

## Before / after
- Before: since 6930a24b (2026-11-17) CineMode's every-plate hold leaves friendly players' plates out, and Duel Vision kept them on only if they were on already. With Emote Vision off, it had no plates to find a duel by from a login on. Target a friendly player once and every friendly player's plate stayed on till CineMode ended. With names only on friendly plates in the game's options, duelists had no health bars.
- After: Duel Vision asks for the plates and their bars itself while it watches (CineMode, open world, the Nameplates page on). Anything else that wanted them lets go as it's done.

## Who relies on the old behavior
(`python -I Tools/audit.py refs UpdatePlates FRIEND_PLAYER_CVARS FRIEND_BODY_CVARS duelPlates`.)
- Players: Duel Vision is on by default. With Emote Vision on (the default) its cards already hold the plates in the open world. With it off, friendly players' plates are now on there, kept invisible. Cities: not watched, as before.
- Other features: markers hidden over friends (MarkersHiddenOverFriends) still keep on what's on, and ask for nothing: as before. Out of CineMode and in dungeons: another branch, not touched.
- Other addons: none.
- Tests that encode it: friendplayersmatrix, friendretakematrix, logoutletgomatrix.

## States (the matrix)
Duel Vision on or off, the Nameplates page on or off (names on their own), the open world or a city, what else wanted the plates (nothing, a friend targeted, targeted and let go, Emote Vision switched off), in CineMode, in a fight, after it, CineMode over.
Test: Tools/offline/duelplateholdmatrix.lua forever
Test: Tools/offline/duelplateholdmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| duel-plates-hold | duel=on page=on place=open need=none | none | plates+bars |
| duel-plates-hold | duel=on page=on place=open need=emoteoff | plates | plates+bars |
| duel-plates-hold | duel=on page=off place=open need=cleared | plates | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: with Emote Vision off and Duel Vision on, the open world gets friendly players' plates it didn't have (invisible, asleep). Not measured in game: a crowd outside a city.
Not proven: a real duel in game.
Left as it was: markers hidden over friends, in a group with the group's rows off, need plates too and don't ask for them.
