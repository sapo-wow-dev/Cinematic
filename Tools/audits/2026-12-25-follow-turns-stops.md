# Follow Turns: stops with /cine panic, and drifts back after two fights close together (fix card)
Fix: the glide went on after /cine panic (B157); a fight begun before the last one's drift back was due left the view off behind you till the next turn key (B158).
Found by: release review v2.1.74
Code: Camera/CameraFollower.lua: Allowed, Step, ns.FollowTurnsTake, the PLAYER_REGEN events
Clients: both
Base: 3b400d56

## Before / after
- Before: /cine panic stopped everything but Follow Turns: a turn key still moved the view, and the game's own camera follow was held off again.
- After: it stops with the rest, and starts again with /cine resume.
- Before: with Follow Turns kept out of fights (its row, or CineMode), a second fight within Drift back's 3 seconds left the view where it was after both, the game's follow still held off.
- After: the drift back waits for the second fight's end, then runs as after any fight.

## Who relies on the old behavior
- Players: nobody can want either. Always on in fights: unchanged.
- Other features: ns.FollowTurnsTake (Camera.lua's own follow handing over at a fight's start) says no while stopped, so nothing is kept for later.
- Other addons: none.
- Tests that encode it: followturns.lua and Dev/FollowTurnsTest.lua don't cover either.

## States (the matrix)
Stopped or not, with a turn key, a glide, a waiting drift back or a fight under way; kept out of fights or not, the next fight none, soon or late, moved in it or not, your own Camera Following Style.
Test: Tools/offline/followturnsstopmatrix.lua forever
Test: Tools/offline/followturnsstopmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| follow-turns-panic | stopped=yes | * | view left alone |
| follow-turns-two-fights | keptout=yes next=soon | left off behind you, game follow off | behind you |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more flag read a frame while a turn key is down or the view is off; nothing at rest. Not seen in game: the matrix stands in for the camera and the fights.
