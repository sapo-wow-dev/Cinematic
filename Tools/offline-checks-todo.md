# Offline checks: to look at later

Written 2026-12-13, after the speed work in 9087593d, 9ede825f and 7bf2da76.
Nothing here is urgent or agreed to be built. Tick or delete a line when it's settled.

## Around 2026-12-20, after a week of normal use

- [ ] **Did it stick?** From the session logs: the typical commit time, how often
  `Tools/offline/many.py` is used, and how many loops of `run.py` or `audit.py` are left.
  To compare with: commits 81 s before, 28 s after (only 10 commits); 17 h of that week's
  commands were several checks one after another; about 13 h were audit commands.

## The wait in /checkup and /release

- [ ] **Re-test only the fix cards a change can affect.** The biggest one. The ten longest
  of 40 full runs took 12 to 37 minutes, 10 to 26 of them on the fix cards' matrices.
  There are 455 cards and every audit adds more. `Tools/reach.py` already works out which
  matrices a change reaches: start there. Not known: how much it saves, and whether it's
  safe enough for a release. Report both before building.
- [ ] **The other slow checks**, as last timed: the addon kit's touchpoints (490 s), Switch
  against reload (399 s), the sweep (about 330 s per client), simcoverage (264 s).
- [ ] **Names no longer used in `Tools/.cache/prerelease-times.json`.** A renamed check's
  old time stays there, so adding the file up counts it twice (the fix cards were).

## An audit of the checks themselves (a session of its own)

- [ ] Over 600 checks: which are slow, which test the same thing, which could run only when
  the code they cover changes.
- [ ] Rather run one less often than delete it: many are there because something broke once.
  Report first, change nothing without the user's OK.

## Small, only if there's a reason

- [ ] The commit check's smaller parts (known errors, gamepad settings, forward locals) take
  5 to 8 s each. They run beside the addon load, so only tools-only commits (12 to 14 s)
  would gain.
- [ ] `many.py` and `audit.py` run three at a time per command, not for the whole PC: several
  sessions at once can run more. They do wait while under 4 GB is free.

## Looked at, not worth doing

- The stand-in game's frame lookup (`Tools/offline/wow.lua`): a faster version made no clear
  difference.
- More than five addon loads at once in `Tools/offline/check.lua`: there are only five.
- Making the addon smaller for this: loading it is 1.6 s of a 12 s run.
- `panelpagematrix.lua` taking 13 minutes: that's all four profiles in one go. Name one
  (`profile=Balanced`), as prerelease does.
