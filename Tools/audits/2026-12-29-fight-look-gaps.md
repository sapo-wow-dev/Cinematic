# The settled-fight look: a new frame, the power bars, not while frames fade (fix card)
Fix: three gaps the look of 19a956a2 left (B296, B297, B298).
Found by: release audit v2.1.80
Code: Core.lua: OnUpdate (pass.fightSeen); Frames.lua: tickTables.FightLook
Clients: both
Base: 21aee042

## Before / after
- Before: in a settled fight an addon's frame first found stayed up to 5 s before it hid, and a power bar the game set back up stayed as long. While frames faded, every whole pass ran the look first.
- After: both within half a second, as before v2.1.80. No look before a pass while a frame still fades: the old half-second timer brings the pass that looks, once they're done.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: the look's compare (pass.fightSeen) must follow what the last pass drew: not set while fading, so the old timer runs one more pass, which looks.
- Other addons: a frame found or let go by the scan wakes one pass.
- Tests that encode it: fightpassmatrix (kept, cells added), passwake, tickrestmatrix, factslookmatrix, heldwords, raidtileputback, fightwakehold, fadecheap (all kept).

## States (the matrix)
fight-pass: what changed, when, seen by a pass between or not (newframe is new). fight-powerbar: the power bar under a hidden row set back up. The rest of fightpassmatrix unchanged.
Test: Tools/offline/fightpassmatrix.lua forever
Test: Tools/offline/fightpassmatrix.lua retail

## Meant to change
Only these cells may change.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| fight-pass | change=newframe | late | in time |
| fight-powerbar | after=soon | down, late | down, in time |
| fight-powerbar | after=late | down, late | down, in time |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: each look sets the power bars' alpha again, as each pass did twice a second before v2.1.80. Measured offline, 40 raid tiles fading: 100 looks in 100 whole passes to 0, 0.66 to 0.59 ms a pass. Not proven in the game: the game setting a held power bar back up in a real fight.
