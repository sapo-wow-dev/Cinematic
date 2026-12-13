# Range Vision: four small ones (fix card)
Fix: the Style page's Test could start (or leave running) Range Vision's frames while it's off; "yd" and "sec" weren't translated; a line in the log for every target and crossing; a British "grey"
Found by: audit 2026-12-12 (checkup e6893d10.., Range Vision before its first release)
Code: Visions/RangeHint.lua: RangeHint.Demo, Words, ns.RangeHintChoices, Check; Visions/RangeLooks.lua: RangeLooks.Test; Options.lua: KeepText, the attack rows, the row popup's OnUpdate (timed for the profiler); Style/Studio/Frames/FloatingText.lua; Locales/*.lua
Clients: both
Base: b09bb26c

## Before / after
- Before: leaving the Style page stopped a Test that wasn't running, which started the frame's loop with Range Vision off; the other three as above.
- After: off means off; the words come from the translations; the log lines only with detailed logging on.

## Who relies on the old behavior
- Players: none yet (Range Vision hasn't been in a release).
- Other features: Studio's Test and Stop buttons call both.
- Tests that encode it: rangelooks.lua starts Test with the page on.

## States (the matrix)
Range Vision on or off and each Test call; log detail on or off; English or another language.
Test: Tools/offline/rangesmallmatrix.lua forever
Test: Tools/offline/rangesmallmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-off-test | page=off press=hint stop | runs | at rest |
| range-off-test | page=off press=looks start | runs | at rest |
| range-off-test | page=off press=looks stop | runs | at rest |
| range-log | detail=off | lines | none |
| range-yards | language=other | Frostbolt (30 yd) | Frostbolt (30 XX) |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a log a player sends has no range lines unless detailed logging was on.
Cost: less: no frame running while off, no log text built for each target.
