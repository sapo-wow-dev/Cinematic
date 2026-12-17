# Release and check tools that say where they are (plan, 2026-12-17)

A plan only: no code is changed by this file. Written after a day when
`python -I Tools/prerelease.py --nogame` printed one opening line and then
nothing for 17 minutes (a clone with no kept runs: 40+), and nobody (the user,
an agent) could tell hung from 10 % from 90 %, or give an ETA.

## 0. What went wrong, in one paragraph

`Tools/prerelease.py` main() builds ~780 `Job`s and `run_jobs()` polls them
every 0.05 s. It already knows, at every poll, how many jobs are done, which
ones are running and each job's last time (`Tools/.cache/prerelease-times.json`,
`read_times()`): it just never says so. It prints the opening line (line 954),
and every PASS/FAIL line only in the loop after the whole pool is done (lines
966-972). Its slowest stage, the job "fix cards' matrices vs the last release"
(`cores=CORES, last=True, limit=1800`), runs `Tools/audit.py prerelease`
(`cmd_prerelease`, line 911): 793 unique tests x (old code + new code) through
a `ThreadPoolExecutor`, `pool.map(one, tests)`, which hands answers back **in
order**, and `report()` prints them only then, with a single closing line
`audit matrices vs <ref>: N tests, F FAIL`. Because `Job` writes each job's
output to a file and `judge_*` reads it after exit, the audit's output is not
visible to anyone until the job ends. The skills run the whole thing as
`prerelease.py < /dev/null > <scratchpad>/prerelease.txt` in the background
and "read back only `grep -v ^PASS`" at the end (`.claude/skills/release/SKILL.md`
step 3, `.claude/skills/checkup/SKILL.md` line 59).

Two facts from the history that the plan must respect:

- `Tools/.cache/prerelease-times.json` (main checkout) says that stage took
  **1500 s** last time, with kept runs, against its own **limit of 1800 s**.
  In a fresh clone `Tools/.cache/runs` (runcache) is empty, so every old-code
  run is done from scratch and the stage can pass 1800 s and be stopped:
  "stopped after N s: never finished (stuck?)" (`Job.done`). Not verified for
  today's clone run; it is what a ticking limit with no display makes
  invisible until it happens.
- 784 checks, 16128 s of work in all, ~17 min wall on 16 cores
  (`prerelease-times.json`). The long ones: audit matrices 1500 s, the two
  "setting changed while playing" runs (`switchreload.py`, `cores=3`)
  719/656 s, addon kit touchpoints 661 s (`cores=4`), the two sweeps
  ~490 s, the four "Options > Nameplates through CineMode" runs ~390 s,
  simcoverage 394 s.

## 1. Inventory: what each entry point prints while it runs

"Live" = a line per unit of work as it finishes. Times: typical (kept runs
present) / worst (fresh clone, no runcache) where known; "?" = not measured.

| Entry point (file / function) | Prints while running | Typical / worst |
|---|---|---|
| `Tools/prerelease.py` main, `run_jobs` | opening line only; every result at the end | 17 min / 40+ min |
| `Tools/audit.py prerelease` (`cmd_prerelease`) | nothing; one summary line + FAIL lines at the end (`pool.map`, in order) | 25 min (1500 s) / over its 1800 s limit? |
| `Tools/audit.py since` (`cmd_since`) | nothing until done | ~577 s (times file) / ? |
| `Tools/audit.py card` / pre-commit's matrices (`cmd_card`, `diffs`, `side_by_side`) | end only (`pool.map`) | seconds-minutes |
| `Tools/offline/sweep.lua <client>` | end only (the job's output is judged afterwards) | ~490 s / ? |
| `Tools/offline/switchreload.py <client>` | end only | ~720 s |
| `Tools/addon-kit/touchpoints.py`, `misses.py`, `rulewalk.py` | end only | 661 s, ?, ? |
| `Tools/upgrade-check.py` | end only | ? |
| `Tools/addon-check.py` | end only | ~61 s |
| `Tools/release-audit.py` (`snapshot`, `since`, `base`, `areas`, `impact`) | the answer at the end | seconds |
| `Tools/offline/many.py` (`run`, `main`) | **live**: a PASS/FAIL line per check as it ends (line 122), summary at the end | up to `--limit` 1800 s a check |
| `Tools/offline/run.py <test.lua>` | the Lua test's own prints (whatever it `print`s, unbuffered if lupa is not buffered: not verified) | seconds-13 min |
| `Tools/testqueue.py` | its own queue lines (in-game runs: out of scope here) | n/a |
| `Tools/release-log.py` (`add`, `show`) | not a runner: records step start times for work-vs-waiting. Reused below as the release's step view | n/a |

`many.py` is the model to copy: one line per finished check with its time.
Nothing else in the release path does that.

## 2. One shared progress convention

### 2.1 The helper: `Tools/progress.py`

A small, import-only module (no dependencies, importable by `python -I` tools
through `sys.path.insert(0, dirname(__file__))` the way `audit.py` already
imports `runcache`). API, three calls:

```python
import progress
run = progress.Run("prerelease", stages=["checks", "audit matrices"], total=784,
                   expect=times)                 # expect: {check name: last seconds}
run.stage("audit matrices", total=793)           # a new stage begins
run.running(names)                               # the checks running right now (a list of short names)
run.done(name, ok, seconds)                      # one finished; ok False = a FAIL, printed at once
run.finish(ok)                                   # last state written
```

What it does:

- **A line, flushed, on a fixed cadence.** After a completion it prints when
  either 10 completions or 20 s have passed since the last line, whichever is
  first (and always for a FAIL, and on a stage change). Line shape:

  ```
  [progress] stage 3/7 audit matrices: 412/793 done, 6 FAIL, 14:02 elapsed, ETA ~9 min | running: rollliftmatrix retail, duelplateholdmatrix forever, +6
  ```

  `[progress] ` is a fixed prefix (see 6: nothing may start a line with
  `PASS`, `FAIL` or `audit matrices`). One line, under ~200 characters,
  plain text, no carriage-return rewriting (a file or a pipe shows it as it is).
- **The same state as JSON**, atomically replaced (write a temp file, then
  `os.replace`, as `runcache.put` already does) at every line and at least
  every 5 s while something runs, so a watcher sees a heartbeat:
  `Tools/.cache/progress/<tool>.json` (git-ignored like the rest of
  `Tools/.cache`):

  ```json
  {"tool":"prerelease","pid":20648,"started":1781680693,"updated":1781682001,
   "stage":"audit matrices","stage_no":3,"stages":7,"done":412,"total":793,
   "fails":6,"fail_names":["..."],"running":["rollliftmatrix retail","..."],
   "eta_s":540,"eta_basis":"last run times","limit_s":1800,"stage_started":1781681211,
   "state":"running"}
  ```

  `pid` lets a reader tell a dead run from a slow one (`state` stays
  `running` after a crash otherwise; `show` checks the pid is alive,
  using the `process_alive()` already in `prerelease.py` line 357, moved or
  copied into the helper).
- **`python -I Tools/progress.py show [tool]`** prints the same line from the
  JSON (all tools if none given, newest first), with "updated 3 s ago" and a
  `STALLED` mark when `updated` is older than 60 s while the pid is alive.
  Safe to run from a second shell or a second agent while the tool runs,
  including a run started with `run_in_background`. `--json` prints the file.
- **stdout vs file vs both: both.** stdout gets the lines (a person watching,
  and a background run's output file, once the harness lets it be read before
  the end); the JSON file is for `show` and for agents that must not parse
  prose. If stdout is closed or a write fails, the helper swallows it (a
  progress line must never fail a release check).
- **FAILs early.** `run.done(..., ok=False)` prints the FAIL at once, in
  completion order, as `[progress] FAIL <name> (<s> s): <first detail line>`,
  and keeps its name in `fail_names`. The old end-of-run summary stays as it
  is, in job order, so the final output is the same as today (see 6).

### 2.2 ETA

- Per-check expected seconds come from what exists: `read_times()`
  (`Tools/.cache/prerelease-times.json`, written at the end of every run).
  Progress needs no new store.
- Prerelease checks: remaining work = sum of expected seconds of the jobs not
  finished (a running job counts its expected minus time already run, never
  below 0), divided by the cores in use (`CORES`), floored by the longest
  remaining single job (the tail: the audit stage runs alone at the end,
  `cores=CORES, last=True`). Never-timed checks count 15 minutes' limit /
  not at all: they are shown as `+N never timed` rather than guessed.
- Audit matrices: there is no per-test time store today. Add one: the stage
  writes `Tools/.cache/progress/audit-times.json` (test + args -> seconds),
  and a second source is free: runcache already knows which tests' old-code
  runs are kept (`runcache.get(k)` in `diff()`); a kept old run costs ~half.
  Until it has data: ETA = elapsed / done * remaining, labelled `ETA ~9 min`
  only after 10 % is done, `ETA ?` before.
- Print `ETA ~N min` rounded to the minute; above the check's limit
  (`limit_for`, 1800 s for the audit) print `ETA past its limit (30 min)`
  instead, which would have said at minute 5 that today's fresh-clone audit
  was heading for the limit.

## 3. The audit stage specifically (`Tools/audit.py` `cmd_prerelease`)

Today:

```python
with concurrent.futures.ThreadPoolExecutor(workers) as pool:
    for lines, f in pool.map(one, tests):
        report([l for l in lines if not l.startswith("PASS ") or "cells" in l])
        fails += f
print("audit matrices vs %s: %d tests, %d FAIL" % (ref, len(tests), fails))
```

Change, keeping the final output identical:

1. Submit with `pool.submit(one, item)` for each test and iterate
   `concurrent.futures.as_completed(futures)`. For each finished test call
   `run.done("<test> <args>", ok=(f == 0), seconds)` (so the count, the ETA
   and an early FAIL come out), and also `run.running(...)` from a small
   shared set the worker adds to / removes from at its start and end.
2. **Keep the printed result in the original order** with an ordered buffer:
   store `(index -> (lines, f))` and, as each completes, flush the results
   from the next-expected index on while they are contiguous. That prints in
   the same order as `pool.map` does now, only earlier (a test finishing out
   of order waits for the ones before it), so the output the job writes, and
   `judge_audit` reads (`prerelease.py` line 523: lines starting `FAIL`, last
   line starting `audit matrices`), is **byte for byte what it is today**.
   Simplest: print nothing of the buffered result until it is next in order;
   the live `[progress]` lines are the extra, not a change to these.
3. The worker function `one` is unchanged; `diff()` and `report()` unchanged.
   The `[progress]` lines go through `progress.py`, not through `report()`.
4. `many.room()` / `side_by_side` (the memory-limit gate, used by `diffs()` for
   `cmd_card`/`cmd_since`) gets the same change: `side_by_side` yields in
   order today (`pool.map`), and `cmd_since` (577 s) and the pre-commit
   matrices use it. One helper edit there (a callback or a `progress=`
   argument) covers `since`, `card` and the pre-commit run.
5. Add the audit-times store (2.2) here: `one` returns its own seconds.
6. A stage header at the start: `[progress] audit matrices: 793 tests (old code: N kept, M to run)`,
   N from a `runcache.get` pass before the pool starts (cheap: file reads). A fresh clone then says
   "0 kept" in the first line, which is the whole explanation of a slow run.

## 4. Ranked list: cheap wins first

Ranked by minutes of waiting-blind saved per effort. "Saved" = what a reader
no longer loses (a decision: wait, stop, or fix) not CPU time.

| # | Change | Where | Effort | Saves |
|---|---|---|---|---|
| 1 | Audit matrices: `as_completed` + ordered buffer + `[progress]` lines (count, FAILs, ETA) | `audit.py` `cmd_prerelease`, `side_by_side` | small (~40 lines) | the biggest wait (25-40 min) becomes readable; today's whole "is it hung?" |
| 2 | prerelease.py: one line per finished job in `run_jobs`/`main` (count of ~780, FAILs at once, ETA from `read_times`), plus the JSON file | `prerelease.py` `run_jobs`, `Job.done` call site | small (~30 lines) | 17-40 min of blind waiting; FAILs known in minute 2, not minute 17 |
| 3 | `Tools/progress.py` itself + `show` | new file | small-medium (~120 lines) | makes 1, 2 and the rest uniform; a second command for agents |
| 4 | Opening line adds the stage list and "N kept of M" and a "limit" for the long job | `prerelease.py` line 954, `audit.py` | tiny | explains a slow fresh run in line 1 |
| 5 | Limit visible: print `limit_for()` of the running long jobs in the progress line and warn at 80 % | `prerelease.py` | tiny | would have flagged the audit stage heading for its 1800 s limit |
| 6 | The other long single-process tools (`switchreload.py` 719 s, `touchpoints.py` 661 s, the sweeps ~490 s, `addon-check.py`, `upgrade-check.py`): a line per client/file/case with count | each tool's loop | medium, one at a time | they run inside the pool, so their lines help `show` less than 1-2; do them last, by seconds |
| 7 | `release-log.py` step lines feeding the same `show` (a release is "step 7/13: checks, 14 min") | `release-log.py` | small | the release as a whole readable at any time |
| 8 | Ratchet lint (see 4.2) | new `Tools/progresslint.py` | small | keeps new tools from coming back silent |

### 4.1 A test for the helper

`python -I Tools/progress.py --selftest`, in the style of the other
`--selftest`s `prerelease.py` runs as its own jobs (add it as a job "progress
helper's own checks"): it checks that

- cadence: 25 fast completions print at 10 and 20 (+ the stage line), not 25
  lines; a FAIL prints at once; a slow single completion past 20 s prints;
- the JSON is valid at every write and replaced atomically (a reader loop
  never sees a half file);
- ETA: with known times `{a: 60, b: 60}` on 2 cores and one finished, the ETA
  is 30-60 s; with none, `ETA ?` before 10 %; past the limit prints the
  "past its limit" form;
- `show` marks `STALLED` for a stale `updated` with a live pid and `dead` for a
  dead pid (a pid that is not running);
- the swallow rule: a closed stdout does not raise.

And a unit check on the audit change: `Tools/audit.py selftest` (an existing
job) gets one case: three fake tests finishing in order 3,1,2 print their
results in order 1,2,3 (and the progress lines in completion order 3,1,2).

### 4.2 The ratchet lint

`Tools/progresslint.py` in the style of `Tools/offline/stepslint.py` (baseline
file, counts only go down, `--update`, `--selftest`, exit 1 on a rise,
called from `Tools/hooks/pre-commit` next to stepslint at line 139): flags a
release/check tool that can run long without the helper. Rule (cheap, static):

- the tools are the ones `prerelease.py` main() runs and the entry points in
  section 1 (a list in the lint, plus any `Tools/**/*.py` named in a `Job(`
  cmd);
- a tool is **flagged** when its file uses `ThreadPoolExecutor`,
  `subprocess.run`/`Popen` in a loop, `for ... in tests/clients`, or sleeps,
  **and** it does not `import progress`;
- the baseline starts with every current tool listed (they are all silent
  today); each migration removes a line; a new tool starts at none.

Its own check (`--selftest`): a fake tool with a pool and no import is
flagged; the same with `import progress` is not.

## 5. How /release, /checkup and any agent should use it

`.claude/skills/release/SKILL.md` step 3 and `.claude/skills/checkup/SKILL.md`
line 59 say to start prerelease in the background and read the file at the end.
Change to:

1. Start it in the background as today, redirected to a file:
   `python -I Tools/prerelease.py < /dev/null > <scratchpad>/prerelease.txt`.
   Say to the user: "checks started, ~N min (from the last run's times), I'll
   read progress as it goes".
2. **Do not wait blind.** Every few minutes (and whenever the user asks
   "status" or "eta") run `python -I Tools/progress.py show prerelease` (one
   line) and answer from it: stage, done/total, FAIL count, ETA, what is
   running. Do not read the whole output file for this.
3. **Act on early FAILs.** `show` lists `fail_names`; when one appears, the
   agent may open that check's detail then (the scratch folder holds each
   job's own output file named in the JSON as `logs`) and start fixing or
   asking while the rest runs, instead of finding it at minute 17.
4. **Say what is not known:** a `STALLED` or `dead` result is reported at once
   as "no progress for N s, pid X is alive / gone", never guessed as slow or
   hung; an ETA marked `?` or `past its limit` is passed on as exactly that.
5. At the end the old summary is the verdict (`prerelease: all passed`);
   the skills' `grep -v "^PASS"` stays correct once the `[progress]` prefix is
   also dropped: `grep -v -E "^(PASS|\[progress\])"`.
6. `release-log.py add vX.Y.Z "step N <what>"` stays as the release's step log;
   a later change lets `progress.py show release` print the current step and
   its minutes from it (item 7 above).
7. To the user, at each point: the start (what, how long, how to ask), any new
   FAIL (name, one line), the 80 % mark of a long stage with its limit, and the
   end (verdict, three longest). Not every line: the user asked to know
   "where is it", so a line per minute at most, and only changes.

## 6. Risks, what must stay identical, order to build

### Who reads the existing output (grep done 2026-12-17)

- `Tools/prerelease.py` `judge_audit` (line 523): from the audit job's output
  takes every line starting `FAIL` (first 12) and `last_line(output, "audit
  matrices")`. Live lines inside `audit.py`'s stdout must therefore never start
  with `FAIL` or `audit matrices`: the `[progress] ` prefix guarantees it.
  The same for the other `judge_*` functions (they read the last lines or
  lines starting with `PASS`/`FAIL`/`CELL`/"Total:"): progress is printed by
  the **parent** (`prerelease.py`), not injected into a child's output; a
  child tool prints its own `[progress]` lines to its stdout only when it is
  run directly (a `progress.py` check `sys.stdout.isatty()` or an env var
  `CINE_PROGRESS=quiet` set by `Job.start` for children, so a child's lines
  go to its JSON file only while the parent prints for it).
- `.claude/skills/release/SKILL.md`, `.claude/skills/checkup/SKILL.md`,
  `.claude/skills/audit/SKILL.md`: read the end lines (`prerelease: all
  passed`, `grep -v ^PASS`). Update the grep (section 5).
- `Tools/runcache.py` and `Tools/audit.py` `diff()`: no dependence on text
  output of prerelease; they store cells in `Tools/.cache/runs`. Unchanged.
- `Tools/local-room.py`, `Tools/offline/*.lua` (matrix.lua and a few tests)
  mention prerelease in comments or file names only (grep hits): not parsers.
  Not read in full: unverified for `Dev/Prerelease.lua` (the in-game
  `/cine prerelease`, a different thing: do not touch).
- `Tools/hooks/pre-commit` calls `audit.py` for staged fix cards: its output
  is shown to a person at commit time; extra `[progress]` lines there would
  be noise: keep the helper quiet when not asked (`progress.Run(..., quiet=True)`
  for the hook, or only when a stage has more than ~20 items).

### Must stay byte-identical

- The final PASS/FAIL list order, wording and the last lines
  (`prerelease: took N s; longest: ...`, `prerelease: all passed` / `N FAILED`),
  exit codes, `prerelease-times.json` contents and keys.
- `audit.py prerelease`'s printed lines and order (the ordered buffer), its
  final `audit matrices vs <ref>: N tests, F FAIL` line, exit code.
- No new test may change a cell the audit compares; this is output only.

### Other risks

- **Stdout buffering:** progress lines are useless if the harness buffers a
  redirected file: every line is `flush()`ed; `PYTHONUNBUFFERED` is not
  assumed. The JSON file does not depend on it. Not verified: whether the
  Claude harness's background output file is readable before the end (the task
  system says "read the file only if the user asks"; the JSON plus `show`
  avoids depending on that).
- **Cost:** a line every 10 completions or 20 s and one small JSON write every
  5 s is nothing next to 780 child processes (microseconds; no allocation worth
  naming). The `run.running()` list is a set of names, not copies.
- **A progress failure must never fail a check:** every write inside `try`.
- **Two runs at once** (a clone run and the main checkout, as today): the
  JSON name is per tool, not per root. Use `<tool>-<root-folder-name>.json`
  so today's two runs do not overwrite each other; `show` lists both.
- **The 1800 s limit** is a finding on its own: decide separately whether the
  audit job's `limit=1800` is right for a fresh clone (it was 1500 s with kept
  runs). Not changed by this plan; the progress line only makes it visible.

### Order to build it in

1. `Tools/progress.py` with `--selftest` and `show` (item 3), no tool uses it yet.
2. `prerelease.py`: per-job lines + JSON (item 2, 4, 5). Verify the final
   output is identical on a run with `--nogame` (diff of the old and new
   output with the `[progress]` lines removed).
3. `audit.py`: `cmd_prerelease` and `side_by_side` (item 1), with the order
   test added to `audit.py selftest`. Verify: same output, line for line,
   on a small set of tests.
4. Skills text (`release`, `checkup`, `audit`): section 5, and the grep.
5. `progresslint.py` + baseline (all current tools), hooked into pre-commit
   next to stepslint.
6. The other tools one at a time in the order of their seconds (`switchreload.py`,
   `touchpoints.py`, the sweeps, `addon-check.py`, `upgrade-check.py`), each
   removing its line from the lint baseline.
7. `release-log.py` feeding `show release`.

## 7. Not verified

- Whether `run.py`'s Lua `print`s reach a redirected file live (lupa
  buffering) or only at exit.
- Whether today's fresh-clone audit stage hit its 1800 s limit (the run was
  still going when this was written; not read).
- The per-test times of the 793 audit tests: no store exists, so the ETA
  basis for that stage is proportional until the new store has one run.
- How the desktop app's background-task output file behaves for a long run
  (readable early or not); the plan does not rely on it.
- The other entry points' exact current times beyond `prerelease-times.json`
  (`upgrade-check.py`, `rulewalk.py`, `misses.py`).
