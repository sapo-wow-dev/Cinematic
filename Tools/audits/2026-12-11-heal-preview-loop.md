# Heal Vision: the page preview's loop through ns.SetOnUpdate (fix card)
Fix: the Heal Vision page's live preview ticked from a raw OnUpdate with nothing catching errors; a bad setting value threw 10 times a second for as long as the page was open
Found by: checkup 2026-12-11 (release review of 8b4e7e08)
Code: Visions/HealVisionFrames.lua: ns.MakeHealVisionPreview (its tick)
Clients: both
Base: 04c44995bacceeb6a550541c0e9b8db07a3e7c2a

## Before / after
- Before: a setting the preview can't read (a bad value in saved settings or a profile) made an error every tick (0.1 s) while the Heal Vision page was open: the error box or chat filling, the preview frozen.
- After: the error is caught and reported once in the addon's log; after the same error 5 times in 3 s the preview's loop stops (the game's other loops do the same). Settings read fine: no change.

## Who relies on the old behavior
(`python -I Tools/audit.py refs MakeHealVisionPreview`, every hit read.)
- Players: nothing; the preview only draws.
- Other features: none; only the page builds it.
- Other addons: none.
- Tests that encode it: Dev/HealAurasTest.lua's cost steps call preview:GetScript("OnUpdate") 100 times and time it: they now time the wrapped tick (an xpcall more, the profiler's loop label), same verdict bound (under 0.2 ms). Tools/tests/heal-vision-preview.md: no answer about errors.

## States (the matrix)
Reading a setting: fine or throwing.
Test: Tools/offline/healpreviewloopmatrix.lua forever
Test: Tools/offline/healpreviewloopmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| heal-preview-loop | read=throws | thrown | stopped |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the tick's own code is unchanged; it now runs inside ns.SetOnUpdate's xpcall (a few microseconds a tick, only while the page is open). Not proven offline: the in-game cost step's ms with the wrapper (bound 0.2 ms, measured well under before).
