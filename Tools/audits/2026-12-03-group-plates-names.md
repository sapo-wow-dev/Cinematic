# Nameplates: out of CineMode, only a Nameplates column holds friendly player plates on (fix card)
Fix: out of CineMode the friendly player plates were held on by the Friends and Group members rows' Names columns too (default: Group members' names Always), so in any group every friendly player's plate came on outside CineMode, where our names aren't on plates
Found by: release review 2026-12-03 (v2.1.40); the user picked "fix it"
Code: Effects.lua: ns.plates.FriendWants (playersPlate, groupPlate), ns.plates.FriendPlayersHere
Clients: both
Base: 32dc880f

## Before / after
- Before: in a group (or with Friends' names ticked), out of CineMode, the game's friendly player plates were switched on for everyone around.
- After: out of CineMode only the rows' Nameplates columns hold them on (as before a76686ae meant); in CineMode, names and plates both, unchanged.

## Who relies on the old behavior
- Players: nobody chose it: the default Group members' names column turned it on for everyone in a group.
- Other features: CineMode's hold (FriendWants' shownPlayers) unchanged; Recent allies (CineMode only) unchanged.
- Other addons: none.
- Tests that encode it: owncvarslogin.lua (passes).

## States (the matrix)
The row (Group members / Friends), its Names column, its Nameplates column, in a group or not; seen out of CineMode and in.
Test: Tools/offline/friendplayersmatrix.lua forever
Test: Tools/offline/friendplayersmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| friend-players | row=group names=ticked plates=off grouped=yes | out=on cine=on | out=off cine=on |
| friend-players | row=friends names=ticked plates=off grouped=yes | out=on cine=on | out=off cine=on |
| friend-players | row=friends names=ticked plates=off grouped=no | out=on cine=on | out=off cine=on |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: two more row answers every 10 s out of fights (kept, from the same ticked list). Not proven offline: the game's own setting coming back on leaving a group (FriendPlayersHere's set let go, as with no row).
