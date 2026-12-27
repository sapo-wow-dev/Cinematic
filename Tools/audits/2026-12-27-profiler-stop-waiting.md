# Profiler: Stop ends a recording still getting ready (fix card)
Fix: Stop, from chat or the page, did nothing while the settings pages were being made before a recording, which then started anyway
Found by: audit 2026-12-27
Code: ProfilerPage.lua: StartRecording, ns.ProfilerCommand, the Record button, Refresh, DrawRecording
Clients: both
Base: c1f601b7

## Before / after
- Before: with "Getting ready to record" on screen, /cine profiler stop said "No recording is running", the box stayed and the recording started once the pages were made. The page's button read Record and did nothing.
- After: the button reads Stop, and it or /cine profiler stop takes the box away; nothing records. A new recording can be asked for at once, with its own length.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ProfilerCommand StartRecording ShowProfileWaiting HideProfileWaiting MakeLazyPagesSoon`, read every hit.)
- Players: no saved setting read or written.
- Other features: Style Studio and the search queue their own calls with ns.MakeLazyPagesSoon: untouched, the page builder isn't changed (the pages go on being made).
- Other addons: none.
- Tests that encode it: none. profilerpages.lua, Dev/ProfilerBoxTest.lua and Dev/PerfTest.lua start one and let it start.

## States (the matrix)
Idle, armed (waits for the settings to close), waiting (pages being made), recording; stopped from chat or by the button; nothing after, or a new recording asked for before the pages are made.
Test: Tools/offline/profilerstopmatrix.lua forever
Test: Tools/offline/profilerstopmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| profiler-stop | state=waiting stop=chat after=nothing | Record, says none, box up, then records 30 s | Stop, quiet, no waiting box, then nothing records |
| profiler-stop | state=waiting stop=chat after=again | Record, says none, box up, then records 30 s | Stop, quiet, no waiting box, then records 45 s |
| profiler-stop | state=waiting stop=button after=nothing | Record, quiet, box up, then records 30 s | Stop, quiet, no waiting box, then nothing records |
| profiler-stop | state=waiting stop=button after=again | Record, quiet, box up, then records 30 s | Stop, quiet, no waiting box, then records 45 s |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the Profiler page and /cine profiler only, in the seconds after a /reload. The page builder is a stand-in in the matrix (the real one runs in profilerpages.lua). Not proven in game.
