# Test retros (/test-retro)

Each section: one retro, newest last. The next retro starts from the last one's date.

## 2026-12-10: since 2026-11-24 (the first, from the transcript review)
Runs: 584 queued, 168 sessions, 58 over the 3-run budget. Of the 40 sessions with 5+ runs (320 runs): test-bug 60,
setup 33, missed-state 7; next-build 137. See postmortems/2026-12-10-backfill.md.
| Cause | Runs | Sessions | Change | Status |
|-------|------|----------|--------|--------|
| Ids reused, a wait read an old result | 2+ | Nameplate mock, two others | add never reuses a history id | built |
| No record of why a run happened | all | all | --answers/--why/--changed, reevaluation, report, postmortem | built |
| Setup not checked | 33 | 20+ | steps declare needs, the kit checks them all at the start | open |
| Verdicts passing without proof | ~6 | 4 | fail a verdict whose workload never ran | open |
| Fixed-time waits racing the code | ~5 | 4 | polling waits in the kit | open |
| Other client's globals in tests | ~3 | 3 | the stand-in errors on them | open |

## 2026-12-28: since 2026-12-18 (asked as "can we make our tools better?")
Runs: 1166, wasted 329 (28%), avoidable 90.
| Cause | Runs | Sessions | Change | Status |
|-------|------|----------|--------|--------|
| A bug in the test | 212 | - | `add` plays the test offline first, refuses a FAIL (Tools/rehearse.py) | built |
| Setup not met (2026-12-10's "Setup not checked" too) | 26 | - | `on = { ... }` in the kit; "off as it failed" on a FAIL | built |
| A rule already written down, not looked up | - | - | `add` prints the rules (Tools/knownrules.py) | built |

Tried on five past kinds of test bug put back in a copy: four refused offline, the fifth (CineMode never came on)
only once the step said `on = { "cine" }`. Next time compare: test-bug's share of runs (18% here), and how many adds
carry --game-only or --no-tryout ("tryout" in history.jsonl).
