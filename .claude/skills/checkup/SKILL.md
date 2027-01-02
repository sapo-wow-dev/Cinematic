---
name: checkup
description: The user typed /checkup, or asked to audit what's been done lately so the release has less to do. A release without the release - everything /release does before its commits (checks, upgrade check on existing players' saved settings, code audit, player impact flags, commit plan, What's new), on all the work since the last checkup, committed and uncommitted, with every question decided and every chosen fix made now. Saved as a snapshot, a plan and a Tools/checkups.md section, so a /release right after takes under 5 minutes.
argument-hint: "[game] [a ref to start from]"
---

# /checkup

The user (2026-12-09): "instead of waiting to do a full audit for a release
can we have it so i can maybe run that every so often". And (2026-12-10):
"i need /checkup to basically be a release without the release. if i run
checkup then a release after i should expect the release to take less than
5 mins".

So a checkup is the release skill's **phase 1 in full** (steps 1-4a, 7, 7a,
the review and its questions) plus the fixes the user picks and a green
re-run, on all the work since the last checkup: commits and the uncommitted
and untracked files (other sessions' work is the user's own, as in a
release). Nothing is skipped, only done sooner. It ends with a **snapshot**
of the tree it checked, a **release plan**, and a `Tools/checkups.md`
section. Then `/release` checks that nothing changed since the snapshot
(`since`, 1 s) and only commits by the plan, pushes and tags.

Not in a checkup: translations (the release's steps 5 and 11: no
translations until release), the commits of the planned topics, the push
and the tag. The `/release` after it does those. (The guidebook is no
longer part of a release or a checkup, 2026-12-10.)

Follow the release skill's rules for the whole run: never wait silently
(AskUserQuestion + PushNotification at every stop), keep the conversation
small (long outputs to the scratchpad, subagents report findings only).

A checkup works in C:\dev\Cinematic itself: the release skill's release
folder (its step 1b) isn't used, and its step 9b (what landed since the
review) counts here.

## 1. Where things stand (release steps 1, 2)

Release step 1 (on `main`, not behind `origin/main`, identity, latest tag,
next version) and step 2 (each untracked file: part of the release, dev
tool, or junk, a new `.lua` in a `.toc`, `.pkgmeta` ignores).

```
python -I Tools/release-audit.py base
```

Line 1 is the start ref: the end of the last checkup since the latest tag
that's still in the history (a snapshot counts while the commit it was
taken on is), else the tag. The lines after it name that checkup and list
what it left open. A ref the user gave wins. If the latest tag came from
`/release quick` (no audit), give `base` the last reviewed tag instead
(`base <tag>`), so the quick release's code isn't skipped. If
`python -I Tools/release-audit.py since <start>` says `unchanged`:
"nothing since the last checkup", list what's still open, stop.

## 2. Read point and checks (release step 3)

Take the read point and start the checks from the same tree, in one
command, the checks in the background:

```
python -I Tools/release-audit.py snapshot > <scratchpad>/checkup-read
python -I Tools/prerelease.py < /dev/null > <scratchpad>/checkup-prerelease.txt
```

`R` = the read point's hash. Everything in release step 3 applies, word for
word: every FAIL a finding (with the commit that broke it: `python -I
Tools/reach.py tests --base <start> --new HEAD --run`, or a bisect in a `git
worktree` under the scratchpad, never the main checkout; uncommitted work it
trips on is said as such), the in-game runs (`game`: hand over `/cine
prerelease` and pass `--needgame`, as in the release), test logs and open
ledgers, the test kit, fix cards and changed expectations, built-in
profiles' settings, setting ids, sweep lines, and **the upgrade check**:
every line (`CHANGED`, `NEW ON`, `DROPPED`, `TYPE`, `DEFAULT`, `RELOAD`,
`FALLBACK`, `UPDATE`) on existing players' saved settings gets its verdict
now, and **the game settings check** (`Tools/cvarcheck.py`): a new game
setting or a new write of one is a FAIL until `Tools/cvars-owned.txt` says how
the player's own gets back, as in the release. An upgrade line not named in `Tools/upgrade-declared.txt` is a FAIL: existing
players' settings don't change unless we specifically migrate them (user
rule, 2026-12-12). Keep their value, or declare it with the user's OK. Read
back only `grep -v "^PASS"`. A check already red at the last checkup (its
`[finding open]` line) isn't raised again.

**After any FAIL, follow the release skill's "After a failed check"**: sort
every failure before fixing any.

## 3. Code audit (release step 4, the slice)

```
python -I Tools/release-audit.py areas <start> <R> --out <scratchpad>/checkup
```

Committed and uncommitted work, start -> R. Its last line counts the shipped
lines. Under ~150: read the diffs yourself. Otherwise subagents, all in one
message, **at most 3** (several parts each when there are more), with the
release skill's step 4 brief word for word.
Check each reported finding yourself in the code before it counts.

## 4. Player impact (release step 4a, the slice)

```
python -I Tools/release-audit.py impact <start> <R>
```

With the upgrade check's lines (step 2), the agents' "a player would
notice" notes and the open items of earlier checkups: one list of flags,
one per change, each with the commit (or "uncommitted") and a verdict, as
in release step 4a. Upgrade-check lines an earlier checkup decided are
listed once as decided, never asked again.

## 5. Commit plan and What's new (release steps 7, 7a)

Plan the commits of everything uncommitted at R, exactly as release step 7
(topics, subjects in the house style, files, a file split between topics
named with which hunks go where). Draft What's new as step 7a. Write
nothing yet.

## 6. Decide now (release step 8)

Show the user what release step 8 shows (version, planned commits, checks,
flags for existing players first, findings, the open priority 1 and 2 bugs
(`python -I Tools/bugs.py list --p 1,2`), untracked files left out,
What's new drafts), then AskUserQuestion as it does: each New features
entry, one question per flag that isn't "meant and told" (keep and tell
players, keep the old behavior for existing players, fix it, leave it to
the release), the findings (fix now, leave open for the release, drop), and
the plan (as is, or how to change it). Up to 4 per call. End the turn there
with a PushNotification ("checkup is waiting on you: 3 flags"). A checkup
with nothing to ask goes on to step 7 at once.

## 7. Fix, re-check, snapshot (release steps 9, 9a, 9b)

- Each fix the user picked: through the /audit skill (a card, its own
  commit, only its hunks staged). A flag answered "keep the old behavior
  for existing players": its once-only update or gate, same way.
- Sweep stand-in noise and meant profile-setting changes: their `--update`
  runs (release steps 3 and 9a), with the user's OK from step 6; the
  snapshot files join the plan's topic that changed the defaults.
- **What landed meanwhile** (other sessions keep working):
  `python -I Tools/release-audit.py since <R>`. Files other than this
  checkup's own fixes: audit them as release step 9b does (`areas <R>`,
  `impact <R>`), add them to the plan, and ask once if they raise anything.
- If anything changed since R (fixes, landings, updates): take a new check
  point and run the checks again. If step 2 had a FAIL, follow the release
  skill's "After a failed check": fixes as one batch, then
  `python -I Tools/prerelease.py --after-fail < /dev/null` in place of step 2's
  second command. With no FAIL, the same two commands as step 2. Either way
  the run must end `prerelease: all passed`. Then `since <that point>`: unchanged means
  the point is the end; changed means read and check what came in, and run
  them again. With nothing changed since R, R is the end.

`E` = the end snapshot: the tree the checks passed on, every file in it read.

## 8. Write it down

Append to `Tools/checkups.md`, one section per checkup:

```
## YYYY-MM-DD <start>..<E>
Read: <n> parts, +<a> -<b> shipped lines; <k> commits + uncommitted
Checks: all passed on <E> | <n> FAIL
- [finding open] check <name>: <what fails> (<commit that broke it>) -> <fix>
- [flag decided: <the user's choice>] <what the player sees> (<commit>)
- [flag ask] <...>                       (left for the release)
- [finding open] <file:line what goes wrong> -> <fix>
- [finding fixed <hash>] <...>
- [finding dropped] <...> (<the user's reason>)
```

The header must be exactly that form (`base` parses it). A finding fixed
later: change its line to `fixed <hash>`.

**The bug list** (`Tools/bugs.md`, the user, 2026-12-12), through
`python -I Tools/bugs.py` only (its first lines list the commands):
- each finding still open that a player could hit: `add --p <1-4>`, with the
  client, `--know` (file:line, the cause or "not known") and `--next`. Read
  in the code only, never seen happen: `add --suspected`. Refused as the
  same bug: `set` or `open` that row instead; `--new` only when it really is
  another. Failing checks, test-only problems, nits and dev-only code stay
  in `checkups.md`;
- each listed bug fixed since: `fixed <id> <commit>`, or `uncommitted` when
  its fix is in the release plan (name the id in that planned commit, so
  the release can give its hash). Refused until its two questions are
  answered (`.claude/skills/fixbug/two-questions.md`): really search, don't
  fill them in to get past it;
- `fixes <start>`: the player commits no row names. Read the ones whose
  subject says something was wrong ("no longer", "instead of"): a bug that
  was in a released version gets a row and `fixed`. Features, and bugs that
  never shipped, don't;
- then `check`: all passed.

Write the release plan to `Tools/.cache/release-plan.md` (git-ignored,
replaced each checkup):

```
snapshot: <E>
version: vX.Y.Z
checks: all passed on <E>   (or: <n> FAIL, left for the release)
## commit 1: <subject>
<files; a split file: which hunks>
<bugs it fixes: B12, B15>
<body, if any>
## commit 2: ...
## what's new
<each approved New features entry, exactly as it goes in Changelog.lua and esES.lua, and its commit>
## left out
<untracked or uncommitted files not in any commit, and why>
```

Commit `Tools/checkups.md` and `Tools/bugs.md` alone (stage + commit in one command, `Dev:
checkup <start>..<E>: <n> flags, <m> findings` as the subject, no
Co-Authored-By line, dev-only, no What's new). `since` leaves both files out,
so committing them doesn't make the snapshot stale. Nothing to report still
gets a section: it moves the start.

End with: what was decided and fixed, the bugs added and fixed in the list, and "/release now: under 5 minutes
while nothing changes (`since <E>`)", or what's left open that the release
will ask.

## How /release uses it

Release step 1 runs `since`. **Unchanged**, with the plan naming E and no
open item: the checkup was the review, so `/release` skips steps 2-8, writes
the plan's What's new entries, commits by the plan, pushes and tags.
**Changed**: it does phase 1 on the change only (`areas <E>`, `impact <E>`,
the checks again when code or checks changed) and reviews that with the
saved plan. **Stale** (E's commit rebased away, or no checkup since the
tag): the full release from the tag, nothing lost.
