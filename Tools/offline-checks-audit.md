# Offline checks: do we need them all (2026-12-19)

A report. No check was deleted, moved or added.

## Size

796 listed Lua checks, and 821 fix card runs from 522 cards.

## Never run by a release: 24 checks

`found_tests()` takes a file only when its own text holds `"PASS`, `"FAIL ` or `"ok  `, and
leaves matrices to the fix cards. These fall between the two. All 24 were run today: 22 pass, 2 fail.

| Why missed | Checks |
|---|---|
| The verdicts are printed by restclock.lua (7) | cdmrestmatrix, chatcopiesrestmatrix, chatserverrestmatrix, combattextrestmatrix, manacostrestmatrix, questglowrestmatrix, rangekickrestmatrix |
| The verdict is printed another way (8) | blobsparked, fightbuffs, gatingtest, grouprevealkit, partyhiddenkit, rangekeep, rangepress, uncoveredlbkit |
| A matrix no fix card names (9) | cdmiconshape, cdmroundmatrix, chatkeeptabmatrix, grouprevealmatrix, layoutoldmatrix, minionscascadematrix, spellbookgroupmatrix, threatpercentmatrix, welcomeprdmatrix |

**Failing, also on the last commit (8d531cb9 with today's load.lua):**
- `grouprevealmatrix`: 100 failed, 316 passed (nothing brings the frames up, you joining included).
  It also exits 0 with FAIL lines.
- `grouprevealkit`: 6 pass, 4 fail.

**Cause: the stand-in game, not the addon.** Both broke at 5a76e9bb (2026-12-16), which parks the faded
minimap off screen on Forever. Parking reads `GetRect()`, which wow.lua doesn't have, so it answers with
a stub; the frames pass then errors comparing a number with it (Frames.lua:16919). With one line added to a
copy of wow.lua, `GetRect` returning numbers, both pass (kit 10 of 10, matrix 416 of 416).

A second stand-in gap, failing nothing: `GetBindingKey` answers with a stub (QoL/Reload.lua:543).

Done the same day. Both are in wow.lua; `GetRect` answers with nothing, as the game does for a region it
hasn't placed (numbers broke platematch.lua). The release's finder now picks up matrices no fix card names
and tests whose shared helper prints the verdicts, and reads "ALL PASS: ..." and "N checks, 0 failed" as
passes. `gamepadmode.lua` (a stand-in) and `tabswitchdupes.lua` (a survey whose rule was turned back,
f5594989) are left out.

After a failure: `python -I Tools/prerelease.py --after-fail` runs what failed plus what the changes since
can reach (the release skill's "After a failed check").

Failures left after the first full run, traced the same day: manacostrestmatrix (retail),
minimaptarget and simcoverage fixed; kitbatch2 passed both clients later (cause not traced);
simprobe fails on Dev/SimProbeTest.lua's unfinished "platecombat" step (not committed).

## Run twice in a release: 35 checks, 319 s of work

A listed check and a fix card's matrix, same script and arguments. The card's run checks the same pins
on the new code. The biggest are cvarputbackmatrix (85 s for both clients) and rollplacedefaultmatrix.
23 of the 35 are in OFFLINE_TESTS by hand.

Recommended: skip the listed run when a card has the same one.

## Nothing found to delete

- Every script a fix card names exists. No matrix lacks pins. No two scripts are identical.
- 18 groups of different scripts call the very same functions. Their names cover different features;
  they were not read. Calling the same functions doesn't show they check the same thing.
- 77 of the 872 kept times are for names no longer run. Harmless except when adding the file up.

## Not done

- No code was broken on purpose to see which checks catch it.
- No full release run, so which listed checks pass today is not known.
- Memory peaks per check were not measured.
- Failure history starts now: prerelease.py writes Tools/.cache/check-failures.tsv.
