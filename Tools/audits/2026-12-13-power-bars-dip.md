# Personal power bars: no dip as a fight starts or ends (fix card)
Fix: on WoW Forever the personal resource display's power bars, up out of a fight because your power is under their Keep up share, went out and came back as a fight started or ended; with the game's display switched off their fade kept being worked out
Found by: checkup 2026-12-13
Code: Frames.lua: personalPower.Levels, AfterFade; UI/PersonalResources.lua: Draw
Clients: both (the code is shared; only where power is secret, WoW Forever)
Base: 411510a2

## Before / after
- Before: the bars took the game's curve only once their own fade had ended at 0, and lost it the moment they started up. So they went out and back (2dc6692b fades the way back; before it they snapped back).
- After: they take whichever is further up of their own fade and the curve, as the player frame does (2dc6692b). The display off lets the curve go.

## Who relies on the old behavior
- Players: nobody. Other features: RedrawPowerBars and Hold read personalPower.secretEase, set the same way. Where the game refuses the ease, the plain curve still comes only once the bars are out, as before.
- Other addons: theirs on those rows (EllesmereUI's) have no secret share here.
- Tests that encode it: none. secretease.lua (both ways) covers the player frame.

## States (the matrix)
Your power under or over the share x a fight starting, one ending, your power crossing the share, the display off.
Test: Tools/offline/powerbardipmatrix.lua forever
Test: Tools/offline/powerbardipmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| power-bars-dip | power=under move=fight-starts | dips | stays up |
| power-bars-dip | power=under move=fight-ends | dips | stays up |
| power-bars-dip | move=display-off | let go: 1, still easing | let go: 1 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: those bars only. Not proven offline: the real bars (the player frame's same ease was seen in game, player-frame-fade ledger).
