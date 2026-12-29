# The frames pass in a settled fight: a small look, the pass on a change (fix card)
Fix: with nothing changing in a fight, the whole frames pass still ran twice a second.
Found by: audit 2026-12-28 (the profiler recording of 15:36, Tools/perf/reports/forever-2026-12-28-1536.md)
Code: Core.lua: OnUpdate (fightLong, pass.fightSeen); Frames.lua: tickTables.FightLook, ns.FramesWatch, wake.softRare
Clients: both
Base: f51b2fc9

## Before / after
- Before: nothing a player sees; ~2 passes a second by the timer.
- After: the look every half second asks what no event brings the pass for; the pass comes at once on a change, else every 5 s. ns.perfOld.fightWatch: as before.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: Keep up and Fade to, Wait at pull, the pet frame, Stay up while recharging, ns.KEEP_UP, rule words, target death: each asked by the look. Swing bars shown only in use (on by default): asked by the look, one answer for a pass at the same moment. A hidden frame on the secret health curve: drawn again by the look. The power bars' stand-in under a secret share keeps the old timer, with no look on top for 5 s. The tick's second half keeps its pace.
- A shrunk minimap up again within 0.5 s of shrinking grows back by a wake of its own (ns.SetEntryAlpha), not the timer (fadecheap caught it: it stayed small up to 5 s).
- Not looked at between passes, up to 5 s as out of fights: a faded frame's clicks turned on by something else, a chat window's background or buttons set back by the game.
- Other addons: a faded frame they set back up is put back by the look.
- Tests that encode it: passwake, tickrestmatrix, factslookmatrix, fadecheap, heldwords, raidtileputback, fightwakehold (kept).

## States (the matrix)
what changed (14 kinds), just after a pass or well after, straight or changed back after a pass that saw it; a faded frame put back up by the game, first time or again; a swing bar starting or stopping, with the timer's passes only or events' between.
Test: Tools/offline/fightpassmatrix.lua forever
Test: Tools/offline/fightpassmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: something the pass read in a fight with no event and no line in the look would show up to 5 s late, not 0.5 s. Out of fights the pass has waited 5 s since 2026-12-03 with the same watch. Not proven offline: secret health and power in a real fight (the fight run).
