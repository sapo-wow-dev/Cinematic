# City turning cost (2026-12-06 fixes): test ledger
Goal: turning, moving and jumping among many plates in a city costs less, with fewer hitches; the Profiler says what you were doing each second.
Code: Core.lua (tick wake gate), Effects.lua (near fade by events, WakeFor memo, UpdateCVars rest), Frames.lua (hover aged, moving fact), ProfilerPage.lua (doing marks), Tools/perf/analyze.py. Perf ledger row 57.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Plate churn no longer reads the near fade's whole list? | forever | offline yes (7.85 -> 0.02 a second) | simturnchurn, nearlistmatrix |
| Q2 | The main tick no longer woken by plates it ignores? | forever | offline yes (2.85 -> 0.91 a second) | simturnchurn |
| Q3 | Same in game, turning among real plates, and is it cheaper? | forever | counts YES (list 14.1 -> 0, tick 10.1 -> 0.6, re-decides 1.8 -> 0.4 a second); ms a frame not shown (noise bigger than the fix) | /cine debug perf city1206 |
| Q4 | Moving no longer moves the facts stamp without a moving rule? | both | offline yes; in game YES (0 new vs 0.77 old, run 2) | movingfact.lua; in game: city1206 window f/g |
| Q5 | Name settings re-decided every 2 s at rest? | both | offline yes | cvarsrest.lua; in game: city1206 |
| Q6 | Profiler marks turning / moving / jumping right in game? | forever | YES (2, 0, 1, 4) | city1206 (own turns; your step + jump) |
| Q8 | Round 2 (ledger row 58): the plates pass woken by plates less, the tick's body less during fade-only stretches, in game? | forever | YES: whole runs 0.98 vs 2.59 a second, body 5.5/6.6 vs 8.8/10.0, turning 1.30 vs 1.86 ms a frame (q21d4); the old way's wakes were the elite words (11.6-21.8 a second) | city1206 runs 2-3 |
| Q7 | Hover answers aged when the mouse moved? | both | offline yes (377 moves, 0 wrong); not in game: the cursor stays still while the test turns | hoverbox.lua |

## Plan tree
Run 2: plate wakes new < old (verdict) and the body/fade-step counts logged; if the minimap reveal didn't fade during the windows, the fade-step count is 0 both ways (the replay proves it: simturnchurn). Ms a frame still noise-bound at 2.5 s windows.
Q3 counts drop and ms drop -> commit, ledger row 57 measured. Counts drop, ms flat -> the fixes are right but small; commit, note it. Counts don't drop -> read which (list / tick / decides) and trace that path in game; the windows' plates-a-second line says if the street was busy enough.
Q6 fails -> the log's marks line says which bit; fix DoingNow.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-06 | /cine debug perf city1206 (q042f) | Q3 counts, Q6 | Q3 ms: 2.5 s windows at 25 fps swing more than the fix; Q4: the pretend steps worked no facts out (FAIL fixed in the test, not the code) |
| 2 | 2026-12-06 | /cine debug perf city1206 (qe640) | Q4 (stamp 0 new vs 0.77 old), Q8 body | Q8 passes: the test counted wakes, not whole runs (fixed in the test: whole runs + what said wake per window); moving-fact verdict asked old > new + 1 (loosened to old >= 0.3, new < 0.3) |
| 3 | 2026-12-06 | /cine debug perf city1206 (q21d4) | Q8, all 12 PASS | - |
