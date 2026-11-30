# Perf analyzer: one word for fight runs and one plate limit, so like recordings compare (fix card)
Fix: kind_of called older fight recordings "fight" and newer "fights" (never compared); coverage's "many plates" began at 16, kind_of's band at 21
Found by: audit 2026-11-28 (profiler audit A7)
Code: Tools/perf/analyze.py: kind_of, coverage, fights_of / plates_of (new)
Clients: both
Base: HEAD

## Before / after
- Before: a recording without the "slow checks" counts (before 2026-11-22) that started in combat had kind "fight", a
  newer one fighting 15%+ of frames "fights": a fight run never had an earlier one to compare with across that line.
  coverage() read fights from the start only and called 16+ plates "many", while kind_of's band was "20+ plates".
- After: fights_of (share of frames, else the start: "fights" / "calm") and plates_of (start or end, more of the two)
  serve both; "many plates" = over 20 in both.

## Who relies on the old behavior
- Other features: the report's "Kind:" line and trend line, "Recordings still missing". History files in
  Tools/perf/history keep their data; kinds are worked out at read time.
- Tests that encode it: none before.

## States (the matrix)
Python, not a kit matrix. The check: `python -I Tools/perf/analyze.py --selftest` (kind_check): a fight run with and
without the counts gets one kind; 18 plates: "6-20 plates" and coverage "few"; 25: "20+" and "many"; a fight run fills
coverage's solo-fight row. Old analyze.py: 2 fail (fight / fights; 18 plates read "many"); new: PASS.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none (see States) | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: dev tool. coverage now counts a run as a fight run by its share of fight frames (as kind_of), so a run that
started in combat but fought under 15% of frames no longer fills a "fights" row.
