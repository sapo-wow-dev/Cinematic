# Minimap held by a spot: a light look every half second, not a whole pass (fix card)
Fix: while a spot near you holds the minimap up, the whole frames pass was woken every 0.5 s only to ask cursor.Held again. Now a timer of its own asks it (cursor.SpotCheck) and wakes the pass as the spot is let go.
Found by: profiler recording forever-1798485725 (2026-12-28): 103 of its 203 whole passes, 3.36 ms a pass on average
Code: UI/NodeSweep.lua: cursor.ArmSpot, cursor.SpotCheck, cursor.Reveal, cursor.HoldEnd, ns.DotNameUnasked, ns.IsMinimapRevealed
Clients: both
Base: 64ed89e4

## Before / after
- Before: a whole frames pass each half second while held.
- After: the same question at the same pace, the pass left to its events and its 5 s safety timer. Let go, the pass is woken at once.

## Who relies on the old behavior
- The hold (seenAt): renewed by the light look, as that pass did.
- The dot's name by the minimap (cursor.ShowName): shown and hidden by the light look too.
- The quest look's hold end (cursor.HoldEnd): would have woken a pass every 3 s once those passes were gone; not booked while the light look holds.
- A pass that doesn't ask the reveals (flight path, page off, Keep open): stops the light look (ns.DotNameUnasked).

## States (the matrix)
standing by it, walking away, its two minutes up, Reveal unticked, gathered, your place unknown, the sweep switched off: each the old way (ns.perfOld.spotHold) and the new, on the real update tick. Then the reveal not asked for, and asked for again.
Test: Tools/offline/spothold.lua forever
Test: Tools/offline/spothold.lua retail

## Meant to change
Whole passes only: standing by a spot 30 s, 56 -> 5; two minutes, 240 -> 26. The minimap's let-go and the name's end move by 0.2 s at most, but for Reveal unticked: 6.0 -> 5.2 s in the test (it is asked once a second, at another moment).

| Matrix | Cell | Before | After |
|--------|------|--------|-------|

## Risk
low. Something else that only those extra passes kept fresh would now wait for its own wake or the 5 s safety timer, as it does away from a spot. Not proven: the ms in the game.
