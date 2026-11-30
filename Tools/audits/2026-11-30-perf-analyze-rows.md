# Perf analyzer: regressions by section, a slow call's hidden time from what holds what, a section's own garbage (fix card)
Fix: three of analyze()'s issue kinds read the flat row list wrong (A4 regressions, A5 hidden time, A6 garbage)
Found by: audit 2026-11-28 (profiler audit A4, A5, A6)
Code: Tools/perf/analyze.py: analyze, slow_calls, slow_hidden (new); Profiler.lua: Record, NoteSlow, SlowOwn (new), ProfileAdd
Clients: both
Base: HEAD

## Before / after
- A4 before: regressions matched rows by name across sections: a same-named part under another section overwrote the
  earlier one, so "Foo" under X was compared with "Foo" under Y (a regression reported on unchanged rows, or missed).
  After: matched by (section, name), `ns.X` and `X` as one.
- A5 before: a slow call's hidden time assumed every listed part sat under the biggest: siblings were taken off as its
  parts (B 4 + C 4 side by side: "B 4 ms hidden"), parts inside parts taken off twice, and the section's own
  unexplained time never named. After: the recorder keeps each part's start and end (each part over 0.5 ms) and ends
  the slow-call line with "; own: ...": each one's time no part inside it covers, the section's too; the analyzer names
  each over 2 ms. Older lines: only the least that's sure, when fewer than 5 parts are listed (every part over 0.5 ms):
  the section's ms minus all parts, the biggest part minus all others.
- A6 before: a section with any part was never flagged for garbage. After: its own KB (its KB minus its parts') is.
- Players: nothing (dev tool). While profiling, a part over 0.5 ms keeps two more numbers; the O(n^2) own sums run only
  for a slow call (over 8 ms).

## Who relies on the old behavior
- Other features: the slow-call lines show in the report window / log as text (ProfilerPage.lua shows lines as they
  are); only analyze.py parses them (`audit.py refs`-style grep: SLOW_RE only). The added "; own:" goes after the parts.
- Tests that encode it: none before (analyze.py --selftest had no analyze() checks).

## States (the matrix)
Recorder: the layout of a slow call's parts: a chain (C in B in A), siblings, both, a ProfileAdd loop inside a part, a
step timed by Core.lua's Step around its own wrapper (same start and end).
Test: Tools/offline/profilerslowmatrix.lua forever
Test: Tools/offline/profilerslowmatrix.lua retail
Analyzer (Python, not a kit matrix): `python -I Tools/perf/analyze.py --selftest` (analyze_check): A4 two cases, A5 five
lines (own-format and old-format), A6 three sections. Old analyze.py: 6 of 10 fail (A4 unchanged rows flagged; A5
siblings -> B, one part -> B only, own line -> nothing; A6 7 KB/s own -> not flagged); new: PASS.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| profiler-slow | layout=chain | B 6.0, C 3.0 | B 6.0, C 3.0 ; own: A 4.0, B 3.0, C 3.0 |
| profiler-slow | layout=siblings | B 4.0, C 4.0 | B 4.0, C 4.0 ; own: B 4.0, C 4.0, A 2.0 |
| profiler-slow | layout=mixed | B 5.0, C 3.0, D 3.0 | B 5.0, C 3.0, D 3.0 ; own: C 3.0, D 3.0, A 2.0, B 2.0 |
| profiler-slow | layout=added | B 7.0, loop 5.0 | B 7.0, loop 5.0 ; own: loop 5.0, A 3.0, B 2.0 |
| profiler-slow | layout=step | ns.S 6.0, S 6.0 | ns.S 6.0, S 6.0 ; own: ns.S 6.0, A 4.0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: dev tool. A ProfileAdd part's start is taken as "now minus its ms" (its caller timed it just before); a page
build's pause (ns.pageBuildPause) shortens a part's ms but not its start, so a part spanning a pause may be read as not
inside its caller (own then too high for the caller, never hidden lost). Not proven offline: real slow calls with
fights; read the next normal run's slow-call lines (ledger).
