---
name: test-retro
description: The user typed /test-retro, or asked why tests take so many runs, what the test kit should learn, or to go over the post-mortems. Reads the test queue's history (why each run was queued, which were wasted) and every post-mortem since the last retro, groups the wasted and avoidable runs by cause, and comes back with the few kit / queue / preflight / skill changes that would have saved the most runs, each with the runs it would have saved and its own check. Builds them only after the user's OK.
argument-hint: "[days, default: since the last retro]"
---

# /test-retro

The user (2026-12-10): "i often find myself running tests 10-20 times
easily. we need a way to easily iterate on it too. have sessions provide
feedback, lessons learned, post mortems." The queue ran 582 tests in 17 days;
58 sessions went past the 3-run budget.

Every `testqueue.py add` now says why (the /test skill, "The justification"),
`wait` flags runs that didn't really run, and sessions past the budget write
a post-mortem. This skill turns those into changes so the same kind of run is
never wasted twice.

## 1. What happened

```
python -I Tools/testqueue.py backfill
python -I Tools/testqueue.py report --days <N>
```

`backfill` picks up runs the history missed (from Tools/tests/logs); N is the
days since the last retro (the newest section of `Tools/tests/retros.md`), 14
if there's none. Then read, in full:

- every post-mortem in `Tools/tests/postmortems/` dated since then;
- for each session over budget with no post-mortem:
  `report --session "<title>"`, and its ledger's `## Reevaluation` sections;
- `Tools/tests/postmortems/2026-12-10-backfill.md`, the first review, for the
  causes already known (don't rediscover them; check whether they came back).

Long outputs go to the scratchpad. Several sessions to read: a subagent each,
reporting causes only.

## 2. Group by cause

Count wasted runs (`test-bug`, `setup`, `user-redo`, all-skip, stopped,
cut-off) and avoidable ones (`missed-state`, and probe chains: one question
asked over several runs) by their **cause**, not their session: "a step
trusted the addon list the last run left" is one cause across five sessions.
For each cause: how many runs it cost, which sessions, and whether a change
for it is already in (a post-mortem's "Changes made"). A cause that came back
after a change: that change didn't work, say so.

`next-build` and `confirm` runs are progress, not waste: leave them out,
unless one session has many (a phased build: the no-phases rule).

## 3. The fixes

The top causes (by runs cost, at most five), each with **one concrete change
that would have caught it before the run**, best first:

1. an `add` check in Tools/testqueue.py (refuses the run, like `--no-solo`
   and the pin checks): catches it for every session, at no in-game cost;
2. the kit (Dev/TestKit.lua): a setup it does itself, a precondition that
   SKIPs with its reason instead of passing empty, a probe that logs more;
3. an offline check (Tools/offline, the sim) or a preflight on disk;
4. a skill line (the /test skill and the rest): the weakest; only when code
   can't catch it.

Report each as: the cause, the runs it cost (sessions), the change (file,
what it does), the runs it would have saved, its check (a selftest case, an
offline test, or a kit step), and its cost in game (Performance line).

Then wait for the user's OK. On the OK: build them all, each with its check
(testqueue selftest, run.py, kitcheck), one test run if any touch the kit.

## 4. Write it down

Append to `Tools/tests/retros.md`:

```markdown
## <date>: since <date>
Runs: N, wasted W (x%), avoidable A. Over budget: S sessions.
| Cause | Runs | Sessions | Change | Status |
```

Status: built (commit), turned down (the user's words), or open. The next
retro starts from this section, and checks whether the built changes cut
their cause's runs.
