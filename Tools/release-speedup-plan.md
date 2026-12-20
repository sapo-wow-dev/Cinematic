# Faster releases: plan (2026-12-19). OK'd and applied 2026-12-20.

As built, change 4 saves about 1.5 min a run, not 3-4: the setting-change check
alone took 595 s in v2.1.68's second run and sets how long the run takes.
Splitting that one job into parts is the next saving (not done). The reach map
has not been refreshed yet: the first /cleanup does it.

## Where v2.1.68's time went (release log, read at about 16:20)
| Part | Time |
|---|---|
| Fast gate | 0.5 min |
| Checks, with scans and audit beside them | 13.6 min |
| Your review | 4.9 min |
| Step 9: fixes (3 audit cards, 11 failed checks) | 22.2 min |
| Step 11a: second check run | still running then |

The first check run is not the main cost. The fixes and the second run are.
v2.1.67 shows the same: two re-runs took 27 and 19 minutes.

## Every step
"Block" = before the tag. "Commit" = when the feature is committed.
"Cleanup" = after the tag. Minutes are estimates from recorded job times.

| Step | Where | Saves | Added risk |
|---|---|---|---|
| Fast gate: luacheck, compile, TOCs, offline load, CVars | Block | - | - |
| Upgrade check, updates on your saved settings | Block, and also Commit | avoids a re-run | none |
| Expectations changed, new fix cards' matrices | Block | - | - |
| Offline sweeps, setting-changed-live, switch vs reload, per-bug tests | Block | - | - |
| Menu Lab (11 states) | Commit (when a settings page changes) + Cleanup | see below | a broken settings layout ships once |
| Touched game frames, rule walk, past misses, uncovered frames, other addons | Cleanup | see below | a clash with another addon is seen one release late |
| Speed and garbage benches, sim, page cost, Nameplates panel on/off, tools' own selftests | Cleanup | see below | a slowdown or a Nameplates panel bug ships once |
| All three "Cleanup" rows together | | about 3-4 min per run | as above |
| Code audit and player impact review | Block | 0 (runs beside the checks) | - |
| Audit fixes: new in this release AND (saved settings, load error, Lua error, taint, lost setting) | Block | - | - |
| Audit fixes: everything else (old bugs, risks, nits) | Cleanup: listed in bugs.md, fixed with a card after | about 5-10 min per fix, plus the re-run if none is left | a known bug stays one more release |
| Player-impact flags, review, What's new | Block | - | - |
| Translations | Block (unchanged; they run during your review) | 0 | - |
| Second check run (11a) | Block, only if code changed | 10-27 min when skipped | none: nothing changed |
| Commit, push, tag | Block | - | - |
| Bug list, report | Cleanup | about 0.3 min | none |

## The four changes, biggest first
1. **Only must-fix findings are fixed before the tag.** With no code change there
   is no second run. This is the large saving.
2. **Catch check failures at commit.** When a commit changes a default or a
   migration: run the upgrade check and declare the line then (about 4 min on a
   busy PC). When it changes a settings page: Menu Lab (about 1.5 min). Rows or
   frames: rule walk (7 s). This is an instruction to the committing session,
   not a new hook. It adds that time to those commits.
3. **Keep the re-run narrow.** `reach.py since` now runs 1660 of 1660 checks:
   the map (2026-12-17) lacks 820 of them, a moved file reaches 739, and a
   change to `Tools/errors/known.lua` alone forces all of them. Cleanup:
   refresh the map (hours, in the background). Also name `known.lua` to the one
   check that reads it. Saving not measured.
4. **Move the dev-only checks to cleanup** (the three rows above). About 3-4 min
   off each full run. Moving the setting-change, switch and sweep jobs too would
   save about 3 min more, but they find bugs players see, so they stay.

## The cleanup step
Starts after the tag, in its own session, on the tagged code:
1. Run the moved checks.
2. Read each difference, then update the baseline (never just accept it). A
   changed expectation still needs your OK.
3. Fix the deferred findings (/audit, one card each). They ship next release.
4. Refresh the reach map.
It never blocks the next release. If it has not finished, the release report
says which checks have not run since which tag.

## What stays true
- Existing players' settings and a broken load are checked before every tag.
- A tag is public at once. Anything moved to cleanup can reach players and is
  fixed only by another release.
- `/checkup` then `/release` already releases in under 5 minutes. This plan is
  for releases with no checkup first.

## Not measured
Times come from runs on a busy PC. The split's saving is from a model of the job
times on 16 cores (the model says 11 min where the real run took 13.6).
