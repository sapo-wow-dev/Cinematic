# Breath Vision: a secret timer name never compared (fix card)
Fix: the breath timer's events compared the timer's name with "BREATH" before checking it was secret; comparing a secret errors in the game
Found by: checkup 2026-12-11 (release review of 3bc77e4e)
Code: Atmosphere/BreathVision.lua: the events handler (MIRROR_TIMER_START/PAUSE/STOP)
Clients: both
Base: 5ba70e0916b774346a90e631104eda5230e5e960

## Before / after
- Before: if the game ever handed the timer's name as a secret (its docs mark it AllowedWhenUntainted), Breath Vision's events handler errored on every mirror timer event; the effect would stop following your breath.
- After: a secret name is taken as breath without being compared, as the code meant; plain names behave as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs BreathVision MIRROR_TIMER_START`.)
- Players: nothing; the Breath tab is off to start and the name has come plain in every run so far (probe q8597).
- Other features: none read this branch.
- Other addons: none.
- Tests that encode it: Tools/offline/breathvision.lua ("fatigue: not ours"), unchanged.

## States (the matrix)
The timer's name (breath, fatigue, secret), the event (start, pause, stop), a breath timer already kept or none.
Test: Tools/offline/breathnamematrix.lua forever
Test: Tools/offline/breathnamematrix.lua retail

## Meant to change
None offline: a secret is a plain table there, so the old comparison can't error. Every cell keeps its outcome.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one condition's order swapped; the same outcome on all 18 cells, both clients. Not proven offline: that the game errors on the old comparison with a secret name (no secret name seen in game yet).
