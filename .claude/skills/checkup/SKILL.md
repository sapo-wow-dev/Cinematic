---
name: checkup
description: The user typed /checkup, or asked to audit what's been committed lately so the release has less to read. The release code audit and player impact audit (the release skill's steps 4 and 4a), done now on only the commits since the last checkup (or the last tag), with findings and flags decided now and written to Tools/checkups.md. The next /release then audits only what came after the last checkup.
argument-hint: "[nothing | a ref to start from]"
---

# /checkup

The user (2026-12-09): "instead of waiting to do a full audit for a release
can we have it so i can maybe run that every so often". A checkup is the
release skill's **steps 4 and 4a** on a slice: the commits since the last
checkup. Same brief, same checks, same verdicts; nothing is skipped, it is
only done sooner and in smaller pieces. What it settles is written down, so
`/release` reads only what came after it and asks only what's still open.

Only **committed** code is read (`HEAD`): uncommitted work keeps changing
and has no hash to mark. The release reads it, as always.

## 1. Where to start

```
python -I Tools/release-audit.py base
```

Line 1 is the start ref: the end of the last checkup since the latest tag
that's still in the history, else the tag. The lines after it name that
checkup and list what it left open. A ref the user gave wins.
If the latest tag came from `/release quick` (no audit), give `base` the
last reviewed tag instead (`base <tag>`), so the quick release's code
isn't skipped.
`HEAD` = `git rev-parse --short HEAD`. Start == HEAD: "nothing committed
since the last checkup", list what's still open, stop.

## 2. The code audit (release step 4, the slice)

```
python -I Tools/release-audit.py areas <start> HEAD --out <scratchpad>/checkup
```

Its last line counts the shipped lines. Under ~150: read the diffs yourself.
Otherwise one subagent per part, all in one message, with the release
skill's step 4 brief word for word (real problems + what a player who
already has the addon would notice; findings only, no summary). Check each
reported finding yourself in the code before it counts: drop what doesn't
hold.

## 2a. The offline checks (release step 3's run)

A checkup reads code, so before 2026-12-09 a broken check waited for the
release: v2.1.49 met 50 red checks at once, most from one commit made that
morning (Quality of Life off for new installs, its tests never updated).
Start it with step 2, in the background, and read it when it ends:

```
python -I Tools/prerelease.py < /dev/null > <scratchpad>/checkup-prerelease.txt
```

(~13 min; the last tag's runs are cached.) Read back only
`grep -E "^FAIL|^prerelease:"`. Each FAIL is a finding, with the commit that
broke it: `python -I Tools/reach.py tests --base <start> --new HEAD --run`,
or a bisect in a `git worktree` under the scratchpad (never in the main
checkout). A check already red at the last checkup (its `[finding open]`
line) isn't raised again. Uncommitted work it trips on is said as such, not
blamed on a commit.

## 3. Player impact (release step 4a, the slice)

```
python -I Tools/release-audit.py impact <start> HEAD
```

Merge its lines with the agents' "a player would notice" notes into flags,
one per change, each with the commit and a verdict (meant and told, meant
but not told, a finding), as in release step 4a. The upgrade check stays a
release-time check (it compares the tag with the whole release; it's quick).

## 4. Decide now

Show the user: the range and its commits (`git log --oneline <start>..HEAD`),
the offline checks (passed, or each FAIL with its commit), the flags worst
first, the findings worst first (file:line, what goes
wrong, the fix). Then AskUserQuestion, as the release's step 8 does: one
question per flag that isn't "meant and told" (keep and tell players, keep
the old behavior for existing players, fix it, leave it to the release), up
to 4 per call; then the findings: fix now (each through the /audit skill:
a card, its own commit), leave open for the release, or drop. End the turn
there. A checkup with nothing to raise skips the question.

## 5. Write it down

Append to `Tools/checkups.md`, one section per checkup:

```
## YYYY-MM-DD <start>..<HEAD short hash>
Read: <n> parts, +<a> -<b> shipped lines; <k> commits
Checks: all passed | <n> FAIL
- [finding open] check <name>: <what fails> (<commit that broke it>) -> <fix>
- [flag decided: <the user's choice>] <what the player sees> (<commit>)
- [flag ask] <...>                       (left for the release)
- [finding open] <file:line what goes wrong> -> <fix>
- [finding fixed <hash>] <...>
- [finding dropped] <...> (<the user's reason>)
```

The header must be exactly that form (`base` parses it). The end hash is
the HEAD that was read, not the commit that saves this file. A finding
fixed later: change its line to `fixed <hash>`. Commit the file alone
(stage + commit in one command, `Dev: checkup <start>..<end>: <n> flags,
<m> findings` as the subject, no Co-Authored-By line; dev-only, no What's
new). Nothing to report still gets a section: it moves the start.

## How /release uses it

Release step 4 runs `base` and audits `areas <base>` (base -> working
tree: commits after the last checkup plus everything uncommitted) instead
of the tag. Step 4a still runs the impact scan and upgrade check from the
tag, and lists the flags checkups already decided as decided (one line
each, not asked again); `[flag ask]` and `[finding open]` lines go into the
review like new ones. A rebase that drops a checkup's end hash makes `base`
fall back to the tag: the full audit, nothing lost.
