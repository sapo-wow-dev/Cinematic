# Offline checks: speed and pruning plan

Written 2026-12-19. Follows offline-checks-todo.md.

**Built the same day; results:**
1. Dropped. A disk cache saved 0.15 s of a 1.4 s load and nothing on check.lua (13.7 s off, 14.3 s on,
   fastest of 7). The 0.48 s below was measured inside one process.
2. Built (reach.py READ_BY, deleted scripts). Ranges where load.lua or wow.lua changed still run all.
3. Menu Lab split into a job a state. The sweep and Switch against reload left whole: neither is the
   longest job of a release, so splitting wouldn't shorten it.
4. Built at three for many.py, audit.py and reach.py. Not prerelease.py: three slots would slow it badly.

The audit: offline-checks-audit.md.

## Measured today

- Compiling the 295 files of Cinematic.toc: 0.558 s. Loading the same bytecode: 0.079 s.
- Fix cards: 524 cards, 1,138 `Test:` lines, 823 distinct runs, 413 scripts.
- `reach.py since v2.1.66` (114 commits, 348 files changed): 1,582 of 1,582 Lua checks run.
  It gave up and ran all because `Tools/addon-kit/baseline-forever.txt`, and with that left out
  `Tools/offline/modules.lua`, changed and no check names it.
- reach map: 778 checks mapped, 18 groups (40 checks) call the very same functions from different scripts.
- Tools/.cache is 1.3 GB, 33,072 files in runs/.

Not known: seconds saved by any item below on a whole run; how much narrowing skips once it stops
giving up; how often each check has ever caught something.

## Speed

1. **Load once, not 1,000 times.** Keep compiled files on disk (Tools/.cache), keyed by path, text and
   Lua version, so every process shares them (load.lua keeps them per process today).
   Saves about 0.48 s per load. Off for loadcost.lua (it measures compiling). Proof: the same
   check outputs with the cache on and off.
2. **Fix cards piling up.** Make reach.py narrow instead of giving up: name the files it can't map
   (which checks read them), and list what is left. Then measure on the last 5 releases how many
   card runs it would have skipped. A release that changes load-time code may still reach nearly all;
   if so, say that and drop this item. Proof: for each past release, every check that failed is in the
   narrowed set.
3. **The big ones.** Split Switch against reload, the sweep and the Menu Lab into parts (by page), each
   its own job, so they fill free cores and a re-run does only the pages a change reaches. No case dropped.
   Proof: the same lines, joined, as the unsplit run.
4. **Three at a time.** One PC-wide slot list shared by many.py, audit.py and prerelease.py, sized by free
   memory and the peaks CINE_PEAK records, keeping 4 GB free and the 3 GB per-run stop. Raising the
   limit past three changes a standing rule: the user's decision. Without it, only the shared list is built.

Build 1 to 4 together, one full run to compare, one commit.

## Audit: do we need them all

Report only. Nothing is deleted or moved without the user's OK. For each check:

- **Cost:** its last time, and its memory peak.
- **Alive:** does it still test code and settings that exist? Does it still pin anything (a matrix with
  no pins only matters in a diff)?
- **Overlap:** the same-functions groups and subsets from the reach map. A lead, never proof.
- **Catches:** for candidates only, break the code it guards (undo the fix its card names) and see
  whether it fails, and whether another check fails too.
- **History:** commits that changed its expectations. Failures aren't recorded today: start recording
  them (check, date, commit) so the next audit has it.

Each check gets one answer: every commit / every release / when its code changes / weekly or by hand /
merge into another / delete. Delete only with: the code is gone, or another check fails on the same break.

Order: the 31 checks over a minute first, then same-functions groups, then the rest of the cards.
