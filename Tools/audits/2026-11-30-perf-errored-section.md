# Profiler: a section that errors no longer swallows the sections after it (fix card)
Fix: an errored wrapped section left `current` set till the frame's end: every section after it that frame was filed as its part, out of the frame's time
Found by: audit 2026-11-28 (profiler audit B2)
Code: Profiler.lua: ns.Profiled's wrapper, FinishSection (new), Calibrate
Clients: both
Base: HEAD

## Before / after
- Before: section X errors (its Finish never runs): X keeps `current` till the watcher's next OnUpdate; Y, a separate
  section later that frame, is recorded as X's part, X's own time is lost, and the frame's measured time (worst,
  spike counts) leaves out both.
- After: while profiling, a section on the main thread runs through pcall: X's time up to the error is recorded,
  `current` is cleared, and the error goes on unchanged (the same message; callers' own pcalls see the same). Y is a
  section and in the frame's time.
- Players: none while not profiling (the wrapper's first line returns as before). While profiling, a game error from
  inside a section shows the stack from the wrapper up (the frames below it are in the message's file:line only).
- Calibration now times wrapped calls as parts inside a section (most wrapped calls are; a section's pcall isn't in a
  part's cost): Tools/perf/wrappertest.py PASS (rows within 15% of the truth over 3 runs).

## Who relies on the old behavior
- Other features: ns.Profiled wraps ~100 handlers and, in deep runs, every ns function. A section called from untimed
  Lua inside a pcall of its own: the same error reaches that pcall. Core.lua's Step xpcall is under "Update tick"
  (its steps are parts, not sections): unchanged.
- Tests that encode it: newtimers.lua, profilerslowmatrix.lua, wrappertest.py: PASS.

## States (the matrix)
X runs fine or errors; on the main thread or in a coroutine; a section Y after it or not.
Test: Tools/offline/profilererrormatrix.lua forever
Test: Tools/offline/profilererrormatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| profiler-error | x=errors thread=main after=section | X 0 [Y 3, P 1]; frame 0 ms; error as it was | Y 3, X 2 [P 1]; frame 5 ms; error as it was |
| profiler-error | x=errors thread=main after=none | X 0 [P 1]; frame 0 ms; error as it was | X 2 [P 1]; frame 2 ms; error as it was |

## Open
A section inside a coroutine (resumed from untimed code) keeps the plain call: pcall can't be yielded across in Lua
5.1, and a section there may yield. If it errors, the old behavior stays till the frame's end (pinned as is).

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: dev tool, profiling only. A section function that yields on the main thread can't (no coroutine there). pcall
adds ~0.1-0.2 us per section call while profiling (a few dozen a frame), inside the section's own time.
