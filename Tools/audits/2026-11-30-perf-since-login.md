# Perf analyzer: "started soon after a login" read from the recording, not a guessed log line (fix card)
Fix: since_login took the last log line matching "cmd: /cine profiler", the stop command too, and missed the page button's start
Found by: audit 2026-11-28 (profiler audit A3)
Code: Tools/perf/analyze.py: since_login; Profiler.lua: StartProfile, Summary (sinceLogin)
Clients: both
Base: HEAD

## Before / after
- Before: a run started with /cine profiler and ended with /cine profiler stop measured from the stop; a run started
  from the Profiler page's button (logs "CPU recording for...", localized) wasn't found: the "started within 180 s of
  a /reload or login" warning was skipped, and the run's login builds read as steady cost.
- After: the recorder saves sinceLogin (GetTime at the start minus GetTime when Profiler.lua loaded: this UI session),
  unlocalized, with the recording; the analyzer reads it first. Older recordings: the log, with the stop command left
  out and the button's English line matched.

## Who relies on the old behavior
- Other features: ProfilerPage.lua saves the summary (new field only). The /perf skill reads the warning.
- Tests that encode it: none before (analyze.py --selftest had no since_login checks).

## States (the matrix)
Python, so not a kit matrix (the kit exports *.lua/Tools/offline only). The check: `python -I Tools/perf/analyze.py
--selftest` (login_check), six cases: command then stop, page button, deep page button, saved figure, saved beats the
log, no start. Old code: 4 fail (190 for 60; None for 40; None for 42.5; 540 for 30); new: PASS.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none (see States) | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: dev tool. sinceLogin counts from Profiler.lua's load, a moment after the login builds start (same frame); a run
started from a non-English Profiler page before 2026-11-30 still isn't found (no saved figure).
