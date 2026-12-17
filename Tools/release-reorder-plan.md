# /release: reorder plan (2026-12-17)

Plan only. Nothing in `.claude/skills/release/SKILL.md` or `Tools/prerelease.py`
is changed until the user says go.

## What the timelines say

| release | work | waiting | where the time went |
|---|---|---|---|
| v2.1.59 | 71 min | 2 | 32 min step 5 (translations count) beside checks; 23 min re-run |
| v2.1.60 | 221 min | 45 | checks 38, re-run after fixes **121**, a third run after failure fixes 56 |
| v2.1.61 | 405 min | 0 | one 398 min step 3 (stale plan, full release) |
| v2.1.63 | 114 min | 41 | checks 46, review wait 41, phase 2 24, re-run **44** |

(From `Tools/release-log.py show`; v2.1.63's last step is still in progress.)

Pattern: the full check run happens **twice or three times** per release
(before the review, after fixes, after failure fixes). Each is 37 to 120 min.
The audit (fix-card matrices, code audit, flags) sits in the first run, so
every fix after the review can make it stale.

Measured in v2.1.63 (run 1: 2,712 s, run 2: 2,208 s):
- 758 checks, ~14,600 s of work. 37 checks over 60 s are 70% of it.
- Main stage: 757 checks, 16 at a time, ~1,111 s (about 12 cores busy: fine).
- Fix-cards matrices start after all of them and run **alone**: 1,601 s
  (run 2: 1,035 s). `Tools/audit.py prerelease` uses `min(8, cpu/2)` = 8
  workers, so half the PC idles, and it keeps the whole stage serial.

## The order the user wants: audit last

Stages, each cheap before expensive, each run once on code that won't change:

1. **Gather** (step 1, 2): identity, tag, untracked files. ~1 min.
2. **Fast gate** (~2 min, `prerelease.py --fast`, new): luacheck, compile, TOC,
   cvar check, upgrade-declared check, setting-ids, offline check.
   Anything red here is fixed *before* the long stage.
3. **Fixes and translations**: the 3 translators start now (they only need the
   code's `L["..."]` keys, not a green run); fixes found so far are made.
   What-new is drafted (7a).
4. **Main checks, once** (~18 min): the 757 ordinary checks, after fixes and
   translations are in. No run before this one.
5. **Audit, last, on the final code**: fix-card matrices (alone, ~17 min,
   or in the fix-cards session in parallel with 4), the release code audit
   (3 subagents), player impact flags, expectations changed.
6. **Review stop** (one): checks, audit findings, flags, translations, What's new.
7. **Phase 2**: fixes the review picks are rare and small: re-run only the
   checks they can reach (below), commit, push, tag.

Why this saves time: today the first long run is thrown away whenever a fix
lands. In v2.1.60 that was 121 + 56 min after a 38 min first run.

## Changes, in order of saving

1. **Fix cards beside the main stage** (the user already started this in a
   side session). In `prerelease.py`, drop `last=True` and give the job
   `cores=8`: it and 8 ordinary checks overlap. Saves ~15 to 25 min per run.
   Risk: the 2026-12-11 note says it hit its 20 min limit beside others; the
   limit stays 1800 s. Memory: each Lua run is capped 3 GB, `many.room()` only
   counts within its own process; the main stage's 8 slots + 8 audit workers
   could reach 16 x 3 GB. Needs the free-memory gate to be shared (a lock file)
   or `--jobs 12` for the rest. **Decide before building.**
2. **Re-run only what a fix can reach** (new `prerelease.py --since <sha>`).
   `Tools/reach.py tests --base <sha> --new HEAD` already names the tests a
   commit reaches. Always run the fast gate; run a heavy check only if reach
   lists it or its file changed. Never skip the final-state fast gate.
   Not known: whether reach.py covers every check in `prerelease.py` (OFFLINE_TESTS,
   found_tests, matrices, sweeps). First build step: compare its list with the
   758 names and report the gap.
3. **Skip the re-run when only locale files changed** (the skill already says
   so at step 11a; make it a rule the script enforces: the compile and luacheck
   of those files plus `translations.py --all` printing nothing).
4. **Audit after the checks** (change SKILL.md): step 4 subagents and 4a start
   when step 4 above ends, not beside step 3. Cost: they no longer overlap the
   long checks, so the release gets ~10 min longer *before the review* but
   loses the re-audit after fixes.
   Alternative to keep the overlap: run subagents on the final code only by
   waiting for translations (3 to 10 min) and fixes first. Prefer this.
5. **Phase 1 writes the same plan a checkup does** (`release-plan.md`) so a
   `/release` with no change after it takes the fast path. It does already;
   no change except the order above.

## Build steps (after the user's OK)

1. Read how `reach.py tests` maps to `prerelease.py` names; list the gap.
2. `prerelease.py`: `--fast`, `--since <sha>`, fix-cards job overlapped
   (`cores=8`, no `last`), shared memory gate. Update its selftest (order,
   cores budget, `--since` picks the right set).
3. SKILL.md: new step order (above), step 11a replaced by "re-run via
   `--since <review point>`", audit last.
4. Dry run on the last tag's commits: time it against v2.1.63's 114 min.
5. Update the release-skill memory with the new order.

## Not known (check before building)

- Why the 757-check stage ends with a long tail: its last 400 to 750 s
  checks start late. Sorting by last time may already be right; reading
  `prerelease-times.json` against the start times would say.
- Whether the old-code half of the fix cards was cached in v2.1.63 run 1
  (1,601 s vs 1,035 s in run 2).
- What the fix-cards session (`fixcards-run`) measures alone, as a baseline
  for change 1.
