# Game timers (Stopwatch, Countdown): test ledger
Goal: the game's /stopwatch window and its big countdown numbers are rows on the Timers page: Always ticked to start with, a CQL word "stopwatch" (counting) for "only while running", and /stopwatch (any way it opens) brings it up ~4 s even when faded.
Code: GameTimers.lua, Frames.lua (rows stopwatch/countdown, word stopwatch), Core.lua (stopwatchReveal), UI/RuleCatalog.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does a faded StopwatchFrame come up for ~4 s when opened (KEEP_UP + Show hook) and fade again? | forever | YES: up at 1.28 s, gone by 6.73 s | qd514 |
| Q2 | Does the rule "stopwatch" show it only while counting (Play/Pause hooks wake the pass)? | forever | YES | qcf1a |
| Q3 | Does TimerTracker's alpha fade the big numbers with its row? | forever | YES | qcf1a |
| Q4 | Frame exists and fades/reveals as a plain alpha: frame is unprotected, not forbidden | forever | tested: StopwatchFrame/TimerTracker shown, drawn, hidden by the gallery (qeb43) | framegallery |

## Plan tree
All yes -> done, confirm run before the commit. Q1 no -> read how the pass treats KEEP_UP for a frame with no Show/Hide-tracked entry. Q3 no -> fade the timer children instead.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-24 | gametimers (q6ea6) | rows, Always up, countdown up, reveal brought it up, running word up, menu box found | Faded steps all FAIL (alpha stayed 1.00): nothing added StopwatchFrame/TimerTracker to the managed list; rows only match frames already on it. Menu step: test passed a string to r:Overlaps, kit error |

## Reevaluation before run 4
- Broke: the rows fade only frames on the managed list; the scanner hooked the stopwatch but never added either frame (the offline check had no list check).
- Unknown: whether the fade, the 4 s reveal and its end, the setting-off case, the rule word up/faded, countdown fade all work once the frames are managed; the Timers box overlap and click.
- Covers: the same 7 steps again; fade/reveal/running/countdown need the frames managed (fixed via ns.AddFoundFrame in GameTimersFind), step 7 Overlaps call fixed. Nothing else is open.
| 2 | 2026-12-24 | gametimers (q9494) | fade, always, running word, countdown, menu box clear and click | reveal came up past the 3 s wait |
| 3 | 2026-12-24 | gametimers reveal (q84f9) | reveal timeline: fade-in 1.25 s, held to ~6.75 s, fade-out 1.25 s | test windows too tight (up within 1.5, gone within 7, 8 s of samples): widened |
| 4 | 2026-12-24 | gametimers full (qcf1a) | everything but one verdict | reveal "up within 2": the shot inside the sampling loop skewed the nominal seconds (test bug) |

## Reevaluation before run 7
- Broke: the assumption that loop index x 0.25 is seconds; the shot in the loop holds it a second or two. Reveal timing windows were guessed three times (3 s, 1.5 s, 2 s).
- Unknown: only the reveal timing on a real clock; run 5's log already showed fade-in 1.25 s, hold to about 6.75 s, fade-out 1.25 s. Every other step passed in runs 4 and 6.
- Covers: the reveal step alone, timed with GetTime (up within 2.5 s, gone by 9.5 s); nothing else needs a run.

## Runs by queue id (the table above counts the gametimers runs only)
| Id | Command | Result |
|----|---------|--------|
| q84f9 | gametimers reveal | timeline captured: fade-in 1.25 s, hold to ~6.75 s, fade-out |
| qcf1a | gametimers full | 16 pass, 1 fail (reveal timing, test bug) |
| qd514 | gametimers reveal | 3 of 3: up 1.28 s, gone 6.73 s |
| qd921 | gametimers menu | 4 of 4: box on Timers Show Advanced, not on Show |
| q0d78 | gametimers menu | 8 of 8: second box (only while it runs) clear, click writes and clears the row rule |

Proven: rows, always, fade, reveal, running, countdown (qcf1a, qd514), menu (q0d78). Retail untested in game. Post-mortem: Tools/tests/postmortems/2026-12-24-feature-fade-blizzard-stopwatchframe.md.

## Reevaluation before run 10
- Broke: the "only while it runs" box wrote a row rule, which hid the stopwatch until it ran; the user wanted a faded stopwatch KEPT UP while it counts (2026-12-24). Replaced by the setting stopwatchKeepRunning (on) through ns.KEEP_UP.
- Unknown: whether a faded stopwatch stays up well past the reveal window while counting, lets go on pause, and fades when the setting is off; whether the new box is clear, clickable and flips the setting.
- Covers: step keep answers the first (up, still up 8 s later, faded on pause, faded with the setting off); step menu answers the second. Retail is not run (Forever only).

## Keep-up while counting (2026-12-24, replaced the rule box)
| Id | Command | Result |
|----|---------|--------|
| qd38e | gametimers keep menu | 12 pass, 1 fail: up only ~6 s after Play, the Play/Pause/Clear hooks went on at the next scan |
| qbc6c | gametimers keep | hooks on at ADDON_LOADED/login: up after 3.29 s; fail was my 3 s guess |
| q6ba3 | gametimers keep | 5 of 5: alpha 0 for ~3 s after Play, then fades in over 1.25 s (up 4.33 s); stays up, fades on pause and with the setting off |

Known: a faded stopwatch takes ~3 to 4 s to appear after Play (cause not found; the open reveal covers the first seconds). Retail untested.

Open (2026-12-28, card Tools/audits/2026-12-28-keep-up-walk.md): the partial walk skipped kept-up frames, likely that cause; fixed offline. Next `gametimers keep` run: does it now start fading in right after Play?
