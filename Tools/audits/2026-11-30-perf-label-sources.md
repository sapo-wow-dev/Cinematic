# Perf analyzer: each profiler row traced to its own source (fix card)
Fix: the analyzer's "Source:" for a row like ns.Profiled("Vitals", Update) was the first "Update" anywhere, in os.walk order
Found by: audit 2026-11-28 (profiler audit A1, cloud session, read-only at e0ca906)
Code: Tools/perf/analyze.py: lua_sources, Index.__init__ (labels), Index.find
Clients: both (offline tool)
Base: HEAD

## Before / after
- Before: 19 of 107 labels traced to another file ("Vitals" -> Effects.lua:2388, "Unit frame dress" -> Options.lua,
  "Weather effects"/"Quest cam"/"Menu wheel"... -> Core.lua:4342), and 17 more answers changed with the disk's file
  order. Every /perf dig that read a row's source read the wrong function.
- After: a label given a function by name traces to that function in the label's own file (the nearest one above the
  ns.Profiled line, else any in that file); a function passed as ns.X to the file defining ns.X; all other lookups
  sorted by file and line (Dev/ last), so the answer never depends on the file order.

## Who relies on the old behavior
- Players: none (offline dev tool).
- Other features: the /perf skill reads the report's Source: lines; Tools/perf/reports/ old reports keep their old lines.
- Tests that encode it: `analyze.py --selftest` (addon ranking only; unchanged and still PASS).

## States (the matrix)
The audit kit's `audit.py diff` exports only *.lua/*.toc/*.xml/Tools/offline, so it can't run an analyzer test on the
old code. The check is `analyze.py --selftest` (new `source_check`: every label's first source is its own file or the
ns.X it's given, and the same answer with the files read backwards), run by hand on both:
- old analyze.py (HEAD): 38 failing lines (19 wrong files, 19 order-dependent, "Addon Conflicts" among them though right).
- new: PASS, all 107 labels.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none (see States) | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: dev tool only. A label whose function is defined below its ns.Profiled line and also above it under the same
name would pick the one above (none today: every label passes). Not proven: nothing in game.
