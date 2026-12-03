# Letterbox: its moving flags in a fight with the world squeezed (fix card)
Fix: ns.UpdateLetterbox holds the bars through a fight that starts with the world squeezed between them, but returned before its flags, so a fight begun mid-slide (or with the bars marked to draw again) read as the bars moving the whole fight
Found by: audit 2026-12-03 (the second-half fades, F3)
Code: Atmosphere/Letterbox.lua: ns.UpdateLetterbox
Clients: both
Base: e5d1e3b0

## Before / after
- Before: with Squeeze the world on, a fight that started while the bars slid (CineMode just on, a pull) or were marked to redraw kept Cinematic's update tick running its second half every tick, the whole fight.
- After: the bars held in the fight count as still; the fight's end marks them to draw again (PLAYER_REGEN_ENABLED, as before), and what was asked meanwhile is drawn then.

## Who relies on the old behavior
- Players: nothing saved; the bars look the same (held in the fight, drawn after).
- Other features: everything that marks the bars dirty during a fight (the letterbox key, Options, ns.RefreshLetterbox, Effects.lua's place bars, Core.lua) now waits for the fight's end, where the watch marks them dirty again: the same redraw as before, which couldn't happen in the fight either (the early return).
- Other addons: none.
- Tests that encode it: letterboxkeymatrix.lua (0 cells changed), idletick.lua, settleholdmatrix.lua.

## States (the matrix)
In a fight with the world squeezed or not, the flag before (moving, dirty, still), in the fight or after its end.
Test: Tools/offline/letterboxfightflagmatrix.lua forever
Test: Tools/offline/letterboxfightflagmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| letterbox-fight-flag | fight=yes before=moving then=inFight | moving | down |
| letterbox-fight-flag | fight=yes before=dirty then=inFight | dirty | down |
| letterbox-fight-flag | fight=yes before=moving then=afterFight | moving | dirty |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Squeeze the world on and a fight starting mid-slide only. Cost: none (two field writes on a path that returned). Not proven offline: the real WorldFrame in a fight (engine rule forever.worldframe.move-out-of-fights unchanged).
