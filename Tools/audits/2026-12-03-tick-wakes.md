# Update tick: the CineMode key acts at once, and the camera speed watch sleeps again (fix card)
Fix: the Toggle CineMode key's snooze, its end and CineMode turned on or off only set idleTick.wake, which a sleeping tick (6668a330) never reads till its next look; and ns.ReleaseSpeed left an empty holders list, so after the first camera speed hold of a session the speed watch never slept again
Found by: release review 2026-12-03 (v2.1.40)
Code: Core.lua: ns.Snooze, ns.Unsnooze, ns.SetEnabled, ns.ReleaseSpeed
Clients: both
Base: 200c07ba

## Before / after
- Before: standing still (the tick asleep), pressing the CineMode key or a snooze ending acted at the tick's next look (up to a second out of CineMode, 0.1 s in it). After any camera move that held a speed (a tilt, flyby, Chat Cam, Quest Cam, a camera script), the speed watch ran every frame for the rest of the session.
- After: the key and snooze wake the tick at once (as before the rest sleep); the watch sleeps once every speed is let go.

## Who relies on the old behavior
- Players: none (the rest sleep is new in this release).
- Other features: HoldSpeed makes the cvar's list again on its next hold (one small table per hold, rare); Held(cvar) reads nil as not held (unchanged). ns.WakeTick does nothing when awake.
- Other addons: none.
- Tests that encode it: tickrestmatrix (the replay bench), idletick.

## States (the matrix)
tick-wake: the tick asleep, then snooze / its end / CineMode on / off by its key. speed-watch: no speed held, or one held and let go.
Test: Tools/offline/tickwakematrix.lua forever
Test: Tools/offline/tickwakematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tick-wake | action=snooze | asleep | awake |
| tick-wake | action=unsnooze | asleep | awake |
| tick-wake | action=cine-on | asleep | awake |
| tick-wake | action=cine-off | asleep | awake |
| speed-watch | held=released | awake | asleep |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: wakes only on a key press; the watch's sleep check unchanged. Performance: the speed watch's per-frame look gone for the session after a camera move; one table per speed hold.
