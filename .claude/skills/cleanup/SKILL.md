---
name: cleanup
description: The user typed /cleanup, or a release just tagged and started this session. The work a release no longer waits for - the checks left out by --no-cleanup (Menu Lab, addon kit, speed benches, tools' selftests), their baselines, the findings the release left unfixed, the bug list, and the reach map that keeps the next release's re-run short.
argument-hint: "[version just tagged] [findings the release left]"
---

# /cleanup

The user (2026-12-19): releases out quicker, with what doesn't have to block
them done afterwards. A tag is already public: nothing here moves or re-pushes
it. What gets fixed ships in the next release.

Version: the argument, else `git tag --sort=-v:refname | head -1`. Another
session may be working in this checkout: commit only your own files (stage +
commit in one command), never stash, reset or switch branches. Say which
uncommitted files of others the checks ran with.

1. **The checks**, in the background:
   `python -I Tools/prerelease.py --cleanup --nogame < /dev/null > <scratchpad>/cleanup.txt`
   Read back `grep -v "^PASS"` only.
2. **Each FAIL**: read the difference before anything. Three answers:
   - a real bug: `python -I Tools/bugs.py add` (or fix it, step 3);
   - meant by the release's changes: update that baseline
     (`Tools/style-lab/build.py --menu <client> <state> --update`,
     `Tools/addon-kit/touchpoints.py --update`, `rulewalk.py --update`,
     `Tools/uncovered.py`'s list). A changed expectation needs the user's OK
     (/audit rule 5). Never update just to pass;
   - the check itself is wrong or timed out on a busy PC: run it alone, then
     fix the check.
3. **Findings the release left** (the argument, and the bug list's rows with
   "after vX.Y.Z (cleanup)"): show them, and fix through /audit, one card and
   one commit each.
4. **The bug list** (`Tools/bugs.md`, through `Tools/bugs.py` only):
   - each listed bug the release's commits fixed:
     `python -I Tools/bugs.py fixed <id> <commit>`. After a release with no
     checkup, also `fixes <prev tag>`, as in the checkup skill's step 8;
   - `python -I Tools/bugs.py ship vX.Y.Z`: bugs fixed in the tag go to "Fix
     shipped" (a player reported it) or Closed. Read the rows it says stay: a
     fix in the release under another hash gets its own, then `ship` again;
   - commit `Tools/bugs.md` alone, `Dev: bug list, vX.Y.Z`, with the full
     hook. Don't push: it goes out with the next push.
5. **The reach map**, in the background, last, only the runs with no entry:
   `python -I Tools/reach.py build --missing --estimate` first; it says the hours
   (the call hook makes a run 2.5x longer; `--all` was ~90 h on 2026-12-22 and
   `build` now refuses over 3 h without `--force`). Start `build --missing` only
   when that is about 2 h or less, else leave it and say so in the report: it
   only shortens the next release's re-run. Never `--all` here.
6. **Record and report**: when step 1's FAILs are all answered, write the tag
   (`vX.Y.Z`, one line) to `Tools/.cache/cleanup-tag`: the next release reads
   it. Report what failed and what was done, what was committed, and what is
   left. A check not run or a FAIL left open: say so and don't write the tag.
