---
name: release
description: The user typed /release. After a /checkup with nothing changed since, only commit by its plan, push and tag (under 5 min). Otherwise gather everything uncommitted in C:\dev\Cinematic, run the checks, audit all shipped code since the last release (one subagent per area) and raise every change existing players could notice as a flag for the user, review it with the missing translations, and stop for the user's review; on their go-ahead, commit it in player-readable commits, push, tag the next version and push the tag (the GitHub Action uploads to CurseForge).
argument-hint: "[quick] [game] [version, default next patch] [anything to leave out or note]"
disable-model-invocation: true
---

# /release

A release takes **everything uncommitted** in C:\dev\Cinematic (on `main`):
here, other sessions' work is the user's own work and is included, unless the
user's words after /release leave something out, and except dev-only features
("Dev-only features" below). Two phases with a hard stop
between them: nothing is committed, pushed or tagged until the user says go.
It works on a copy of all that, frozen as it starts, in a folder of its own
("The release folder" below), so the user and other sessions go on in
C:\dev\Cinematic meanwhile.

What a check line means (the upgrade check's line types, game settings, fix
cards, sweep, setting ids, how `--since` narrows) is in
`.claude/skills/release/reference.md`: read the part for a line that appeared,
not all of it.

Two modes, picked by the first word after /release:
- **`/release`** (no mode word): the two phases below, translations
  included (steps 5 and 11). There is no `full` mode any more (the user,
  2026-12-10): translations are part of every release, and releases don't
  touch the guidebook (`docs/`); the user updates it themselves.
- **`/release quick`**: skips almost all of it: see "Quick release" at the end.

The in-game `/cine prerelease` runs are optional (step 3); `game` anywhere
after /release asks for them this time.

Rules for the whole release (from timing past ones, 2026-11-30, and the
parallel pass of 2026-12-17):
- **Never wait silently.** Every time the release stops for the user (the
  review, a NEW FAIL, code that landed, anything it can't decide), the
  turn ends with AskUserQuestion (buttons), never a question in prose, and
  a PushNotification (load it with ToolSearch) saying what it's waiting on:
  "v2.1.39 is waiting on you: 2 flags to decide". v2.1.37 sat finished for
  8.5 h because its stop was a line at the end of a long message.
- **Log the timeline.** At each numbered step, in the same command as the
  step's first one: `python -I Tools/release-log.py add vX.Y.Z "step N <what>"`
  (a stop: `"step N waiting on you: <what>"`). Step 15's report ends with
  `python -I Tools/release-log.py show vX.Y.Z`.
- **Keep the conversation small**, so a release doesn't run out of context
  (v2.1.37 and v2.1.38 both did, mid-release): long outputs go to a file in
  the scratchpad and only what matters is read back (FAIL lines, summary
  lines, a count); subagents report findings only (step 4) and the
  translators counts only (step 11); whats-new runs
  once over the whole release (step 7a, its question in the review's),
  never again per commit.
- **Run independent things at once** (the user, 2026-12-17). Independent git
  and Python calls go in one tool message (or one command), anything long in
  the background. The CPU-heavy checks run one set at a time (the three-at-a-time
  rule); subagents (API time, not cores) run beside them, **at most 3 at once**
  in all: the audit's and the translators' share that limit, so they never
  overlap.

## The release folder (the user, 2026-12-29)

"so i can keep working on other stuff while its running". The user stays in
C:\dev\Cinematic on `main` (the game loads only that folder); the release is
what moves. `Tools/release-folder.py` (its header says how it merges):
- **`start vX.Y.Z`** (step 1b): copies every file, uncommitted ones too, to
  `C:\dev\Cinematic\.claude\worktrees\release`, on the branch
  `release/vX.Y.Z`. From then to step 14 **every command runs there (`cd` to it
  once) and every edit, a subagent's too, is to a file under that path**: give
  subagents the full path. "The working tree", "uncommitted" and
  `git status` below mean that folder's.
- **Only these run in C:\dev\Cinematic**: `read_log.py`, `testqueue.py` and
  anything else about the game's test runs; `Tools/bugs.py add` (after step
  14a, so two sessions never give out the same id); step 14a on.
- **Edits made in C:\dev\Cinematic after `start` aren't in this release**:
  never looked at, never asked about. The user wants one in: make the same
  edit in the release folder (step 9), an identical edit merges by itself.
- **A fix the user wants to try in game first**: `bring` puts the release's
  changes so far into C:\dev\Cinematic's files (no commit there). Then
  `/reload`.
- **`land`** (step 14a, after the push): the release's fixes, translations and
  commits into `main`; newer edits stay as they are.
- **The release is given up**: `bring`, then `drop`. Never delete the folder
  by hand, never `git merge` the branch.

**Not used by** `/release quick` and the fast path after a /checkup (step 1a):
both are over in minutes and work in C:\dev\Cinematic as before; for them
skip steps 1b and 14a, and push `main` in step 14. /checkup doesn't use it.

## Dev-only features (the user, 2026-12-28)

A release ignores them: v2.1.79 stopped twice and failed two checks over the
Themes 2.0 art, which no player gets. A dev-only feature is one where every
file is out of the player's copy: code only in `CinematicDev.toc`, art and
files under `ignore:` in `.pkgmeta`, its own tools, tests and notes. The test
or tool of a feature that ships (`Dev/IndoorCamTest.lua`) is not one: it goes
in that feature's commit. For a dev-only feature:
- **Uncommitted**: left out, never asked about, before or after the review;
  one line in the report names it. Its session commits it.
- **Already on main**: goes out with the push, never asked about (step 9b too)
  and never a reason to run the checks again.
- **A failed check of its own** (`themestwo.lua`): not a finding, never fixed
  or waited for here; one line in the report. "All passed" means all but these.
- **Still checked, and a finding if wrong**: that it stays out of the player's
  copy (a new texture missing from `.pkgmeta`, code in or called from a file
  that ships). A change to a file that ships is never dev-only: it's reviewed
  like any other, whoever made it.

## Phase 1: gather, check, review (no commits)

1. **Where things stand**, all in one tool message (they don't depend on each
   other; add 1a's `since` to it):
   - `git branch --show-current` must be `main`; `git fetch origin` and check
     `main` isn't behind `origin/main` (if it is, stop and say so).
   - `git config user.name` / `user.email` must be `sapo` and
     `sapowowdev+git@gmail.com` (the public identity: the plus address is
     meant), never the real name or the personal Gmail (see the
     public-identity memory).
   - `python -I Tools/game-versions.py` (~2 s): every live game version, and
     the next ones expected, are in the `.toc` files. A FAIL is fixed first, before the release folder is
     made: "A new game version" below. A `coming:` line goes in the review.
   - Latest tag: `git tag --sort=-v:refname | head -1`. Next version = last
     number + 1 (v2.0.7 -> v2.0.8) unless the user gave one.
   - `git status --short`, `git diff --stat`, and the untracked files.

1a. **After a checkup** (the user, 2026-12-10: "if i run checkup then a
   release after i should expect the release to take less than 5 mins").
   `python -I Tools/release-audit.py since` (the last checkup's end
   snapshot E; ~1 s) and read `Tools/.cache/release-plan.md`:
   - **Fast path**: `since` says `unchanged`, the plan's `snapshot:` is E,
     its checks `all passed on E`, `base` lists nothing still open, and no
     `game`. The checkup was this release's phase 1 and its
     review: skip steps 2-9b, no stop (typing /release is the go, as in
     quick). Version: the plan's, unless the latest tag moved past it
     (then the next one, and say so). Start steps 5 and 11 first
     (translations: the one part a checkup leaves to the release; start
     its three subagents at once and say how many keys when you start),
     10 (the plan's What's new entries, into their commit) and the step 13
     prep while they run, then 13 (the plan's commits, every one with
     `CINE_QUICK_CHECKS=1` but the last, with `CINE_FULL_CHECKS=1`), 14 and
     15. If `since` stops saying `unchanged` before step 13 (another
     session), leave the fast path for the changed one below.
   - **Changed**: phase 1 on the change only, the saved plan as its start:
     step 2 for new untracked files; step 3's checks again only when a
     changed file is code, a check or test, or a baseline (not docs/ or
     `.md` alone: say "checks: ~13 min" when you start them); steps 4 and
     4a from E (`areas <E>`, `impact <E>`; the upgrade check's lines the
     checkup decided stay decided); step 7 adds the changed files to the
     plan's commits; step 8 reviews only the change and anything still open.
   - **Stale or no plan** (no checkup since the tag, E's commit rebased
     away, or a plan for another snapshot): the full release below.
   Say in one line which it is.

1b. **Open the release folder** (all but the fast path), at once: until it's
   done an edit here still gets into the release.
   `python -I Tools/release-folder.py start vX.Y.Z` (~10 s), then `cd` into
   the folder it prints. "already open": an earlier release never ended;
   `status` says what's in it, ask the user (carry on with it, or `bring` and
   `drop`). Tell the user in one line: the copy is made, they can keep working
   here, and work that was uncommitted when it was made is best not committed
   here till the release lands (committed twice, it still merges).

2. **Untracked files** (decide them while 2a runs: they don't depend on its
   result). For each new file decide: part of the release, a dev
   tool, or junk. A new `.lua` must be listed in `Cinematic.toc` and/or
   `CinematicDev.toc` or it never loads. Dev-only ones (only in
   CinematicDev.toc) must be under `ignore:` in `.pkgmeta`; new Tools/Media
   files are already covered by its folder entries. New `Textures/*.tga` need
   only a /reload in game. Anything that looks like scratch output, ask.

2a. **Fast gate first** (the user, 2026-12-17: checks took 46 + 37 min, run
   twice, v2.1.63): `python -I Tools/prerelease.py --fast < /dev/null`
   in the background (~100 s: luacheck, compile, TOCs, offline check, game
   settings, bug list, expectations changed). Anything red here is fixed before
   the long run starts: a fix after it is the thing that makes the long run
   stale. When it passes, step 3 starts **and the audit (step 4) starts with
   it**: phase 1 edits nothing, so both read the same tree.

3. **Checks.** Everything the fast gate didn't run, in one go, started the
   moment the gate passes (background, stdin from /dev/null; its last lines say
   how long it took and its three longest checks):
   `python -I Tools/prerelease.py --after-fast --no-cleanup < /dev/null > <scratchpad>/prerelease.txt`
   (`--no-cleanup`: the developer's baselines, speed benches and tools'
   selftests run after the tag, in /cleanup; the user, 2026-12-19. Never
   drop the flag here to "be safe")
   (`--after-fast` leaves out the fast set, which just passed on this same
   tree: ~100 s not paid twice. If anything changed since the gate, run plain
   `python -I Tools/prerelease.py --no-cleanup` instead.) It runs as many at a time as the
   PC has cores, longest first (the fix cards' job keeps up to half the
   cores; a start waits while the PC has under 4 GB
   free), and keeps the last tag's runs between runs (Tools/runcache.py), so
   the first run after a new tag is the slow one and a re-run after fixes
   (step 9) is quicker. `CINE_NOCACHE=1` runs everything from scratch.
   **Watch for failures while it runs** (2026-12-22: a failure that needs the
   user's OK was only asked after the whole run and the audit; v2.1.70 stopped
   on the user 3 times): the run prints `NOW FAIL  <check> (<s> s): <why>` the
   moment a check ends, with `[needs the user's OK]` for the upgrade check,
   changed expectations and fix cards. Start a Monitor (load it with
   ToolSearch) on `grep --line-buffered "^NOW FAIL" <scratchpad>/prerelease.txt`
   in the same message as the run. A plain `NOW FAIL`: note it for the batch
   below, make no fix mid-run. A `[needs the user's OK]` one: put the question
   (AskUserQuestion, with the PushNotification) at once while the run and the
   audit go on, so the answer is in hand when the run ends; "After a failed
   check" below still decides the fixes as one batch.
   Read back only `grep -v "^PASS"` of the file (the FAIL lines and the
   summary). Between them the gate and this run cover luacheck, the Lua 5.1
   compile of every file, check-toc, the full offline check, the settings
   sweep on the stand-in game (both clients, against
   `Tools/offline/sweep-baseline-<client>.txt`), the matrices of the fix cards
   new or changed since the last tag (not the older ones, the user,
   2026-12-19: never add `--all` here), the
   upgrade check and every once-only update on the user's own saved settings;
   then it reads the last in-game `/cine prerelease` runs from the saved
   settings. Together they must end `prerelease: all passed`. Each FAIL line is
   a finding; **what a line means is in reference.md**. Fix nothing yet;
   failures go in the review.
   - **In-game runs are optional** (the user, 2026-11-30: "dont need to run
     it every release"). Don't hand over `/cine prerelease` and don't wait
     for it. The prerelease line just says when each client last ran it
     (or "never") and whether that run is of this code; a stale or missing
     run is never a FAIL and never a finding. Two cases still count:
   - **After any FAIL: "After a failed check" below**, before anything is run
     again (the user, 2026-12-19: one release ran the checks 5 times, each
     small fix leaving another break downstream).
     - **`/release game`** (the word `game` after /release): the user wants
       them this time. The game loads C:\dev\Cinematic, so the runs are of
       this release only while nothing is edited there: say so with the
       commands. Right after starting the offline run, give the
       commands, each in its own code block: `/cine prerelease` on Forever,
       then on retail, then `/reload`. Carry on with phase 1 while they run
       (about 8 minutes each); the review's stop (step 8) reminds them to
       say "check log". Pass `--needgame` to the prerelease run.
     - **A run of this code that has a NEW FAIL** (the user ran it on their
       own): that FAILs the prerelease line and is a finding.
     Reading results: `python -I Tools/prerelease.py --game` shows each run's
     NEW FAIL lines (passed last time, fail now); `CinematicDB.prereleaseLog`
     in that client's `CinematicDev.lua` has the whole run (screenshots are
     named there). A run counts when it's newer than the last change to the
     code it checks (player code, or its own Dev/Prerelease.lua and
     Dev/Sweep.lua). Each NEW FAIL is a finding; "still failing" lines are
     listed once, briefly.
   - **The scan batch** (not in `/release quick`): the cheap read-only scans
     are started **in the same message as the main run**, in the background,
     each to a scratchpad file, and read back when they end (light on the CPU,
     so they don't break the three-at-a-time rule):
     `python -I .claude/skills/test/read_log.py` (from C:\dev\Cinematic;
     archives every saved test log before a run clears it; look at its FAIL
     counts),
     `python -I Tools/release-audit.py impact` (step 4a),
     `python -I .claude/skills/release/translations.py --all` and
     `python -I Tools/offline/locale_unused.py` (step 5),
     `python -I Tools/release-audit.py base`,
     `python -I Tools/audit.py pending` (expectations changed but not committed:
     each needs the user's OK at step 13, so it's asked at the review),
     `python -I Tools/bugs.py list --p 1,2`, and the greps
     `grep -l "| open |" Tools/tests/*.md` (a ledger with open questions is a
     feature in this release never proved in game; a feature in the diff with
     no ledger and no in-game test run since its last code change is "untested
     in game": each goes in the review with the one test-kit run (/test skill)
     that would settle it) and `grep -l "OPEN BEFORE A RELEASE" Tools/tests/*.md`
     (step 8).

4. **Release code audit: last tag -> this release** (not in `/release quick`),
   **started together with step 3's main run** (the gate has passed, phase 1
   edits nothing, so the audit reads the code the run checks; a fix made in
   phase 2 goes through 9b and 11a like any other). The whole release, not
   only what's uncommitted: commits made between releases were never reviewed
   by one. **Checkups first**: the scan batch's `release-audit.py base` prints
   (line 1) where to start: the end of the last `/checkup` since the tag (its
   commits and the uncommitted work it read were already read and decided: the
   end is a snapshot of the whole tree, so `areas` from it shows only what
   came after), else the tag; then what checkups left open. Say in the review
   which it is. Only what ships counts:
   `python -I Tools/release-audit.py areas <base> --out <scratchpad>/release-audit`
   writes one diff per area (a big area in parts), with the commits since
   the tag that touched it at the top. Its last line counts the shipped
   lines. **A small release (under ~150 shipped lines in all): read the
   diffs yourself**, with the same brief as below, while step 3 runs; a
   subagent costs more than it finds there (v2.1.40's dry run: 1 part, +3
   -1). Otherwise start subagents, all in one message, **at most 3**
   (user rule: 2-3 things in parallel, never more): with more parts than
   that, give each subagent several parts so the count stays at 3
   (general-purpose), each told:
   - read its diff file in full, and the code around each hunk (the whole
     function, its callers, the settings it reads) in the working tree;
   - look for real problems: bugs, nil errors, wrong client branches
     (`ns.isRetail` lumps Classic Era in), secret values compared or used as
     keys on retail/Forever, raw `SetScript("OnUpdate")` instead of
     `ns.SetOnUpdate`, code that runs with its addon or page off
     (`ns.AddonUp`, page switch gates all), taint (protected frames moved or
     shown in fights), Lua traps (the wow-api and lua-multireturn memories),
     leftover debug prints, half-finished work, dev-only code reachable in the
     player copy, player text in British spelling;
   - and, separately, **what a player who already has the addon would
     notice** (step 4a): something on screen that looks, sits or behaves
     differently with no setting changed, something gone, a new thing shown
     they never turned on, a changed control or label, more CPU in fights;
   - report, no edits: each finding with file:line, what goes wrong (inputs ->
     what the player sees), severity (bug / risk / nit), the fix; each player
     change with the commit that made it; "nothing" is a fine answer. Only
     findings and player changes, one or two lines each, no summary of the
     diff or what was read (the reports land in this conversation).
   **Use the wait**: while the main run and the subagents go, do steps 4a's
   scan reading, 5, 7 and 7a yourself (none reads the code the run checks), so
   the review (step 8) is ready the moment the reports land. Only 4a's merge
   into flags waits for their notes.
   Check each reported finding yourself (read the code) before it goes in
   the review: drop what doesn't hold. A fix the user picks goes through
   the /audit skill (a card, its own commit) when it changes behavior;
   step 9.
   **Which findings are fixed before the tag** (the user, 2026-12-19:
   releases out quicker; a code change after the checks means a second run).
   Only a **must-fix**: new since the last tag AND it changes or loses a
   player's saved setting, stops the addon loading, throws a Lua error, or
   blocks an action (taint). Every other finding (an old bug, a risk, a nit)
   is left as it is: add it to the bug list after step 14a (`python -I
   Tools/bugs.py add`, `--next "after vX.Y.Z (cleanup)"`), list it in one
   line at the review,
   and /cleanup fixes it. The user can still ask for one now.

4a. **Player impact audit** (not in `/release quick`). Everything an update
   could change for players who already have the addon, from three places:
   - the upgrade check (step 3: their saved settings);
   - the player impact scan (the scan batch's `release-audit.py impact`):
     `LABEL GONE` (an option, page or message renamed or removed: guides,
     `/cine find`, what they learned), `PAGE`, `COMMAND`, `BINDING` (a gone one
     loses their key), `CVAR` (a game setting Cinematic now touches or stops
     touching, or a new write of one: say in the flag how the player's own gets
     back), `TOC`, `HOOK` (a new hook on a game frame: taint, other addons),
     `LOAD` (more busy-event handlers or OnUpdates: CPU in fights and cities);
   - the subagents' "a player would notice" notes (step 4);
   - the checkups since the tag (`Tools/checkups.md`, `base`'s list):
     `[flag ask]` and `[finding open]` lines join the review like new ones;
     a `[flag decided: ...]` flag (or the scan line it covers) is listed
     once as "decided at the checkup of <date>: <choice>", never asked again.
   Merge them into one list of **flags**, one per change (a scan line and an
   agent note about the same change are one flag), each: what the player
   sees, which commit, and a verdict: **meant and told** (the commit subject
   or What's new says it), **meant but not told** (needs a subject, What's new
   or a once-only update), or **a finding** (with the fix). Every flag goes
   to the user, even ones that look meant: the user decides, never the
   review. A `LABEL GONE` that's only a reworded tooltip may be grouped
   ("5 tooltips reworded") but still listed.

5. **Translations**. Missing (the scan batch's output):
   `python -I .claude/skills/release/translations.py --all` lists, per
   language (all nine in `Locales/`, esES included), every code `L["..."]`
   key each one lacks (`--all`, not only the uncommitted ones: commits made
   between releases and quick releases add keys too). Stale (English that
   was reworded or removed): the plain run (no `--all`) lists them for the
   uncommitted changes, and `python -I Tools/offline/locale_unused.py` (a
   report, no `--fix`) for everything since; its "near" ones are old
   wordings whose translation moves onto the new key. `--langs`: what each
   language lacks that another has. The script only sees literal
   `L["..."]`: also look in the diff since the last tag for new or renamed
   page names (`RegisterSubpage`), and tables run through
   `ns.TranslateFields`. Count what's missing; step 8 starts the
   translators on it.

7. **Plan the commits.** Group the changes into topics, one commit each
   (every subject is shown to players on What's new > All changes). Subjects
   in the house style of `git log --oneline -15`: "Area: what changed, for
   players", American English. Dev-only work never in a subject (body only).
   No "Fixes #N" / "Closes #N" anywhere; "(issue #N)" is fine.
   A file whose hunks belong to two topics: say so; it's split at commit time.

7a. **What's new** (not in `/release quick`; since 2026-11-30 here, not in
   phase 2, so its question joins the review's instead of a stop of its
   own): follow the whats-new skill's steps over the whole release (the
   commits since the last tag and everything uncommitted): decide whether
   any planned topic is a new feature worth a New features entry, and if
   so draft it (its title and text, in the Changelog.lua and esES.lua
   form). Write nothing yet. Usually there's none: say so in one line.

8. **Stop and show the user**, briefly:
   - the version it will be (vX.Y.Z),
   - each planned commit: subject + its files,
   - check results (pass, or the exact failure),
   - **Flags for existing players** (step 4a), its own section near the
     top, worst first: each flag with what they'll see, the commit, and its
     verdict; or "nothing changes for existing players",
   - the release code audit (step 4): how many parts were read, and its
     findings below with the rest,
   - in game (one line): when each client last ran it and whether it's of
     this code, its NEW FAIL lines if any; with `game`, "running: say check
     log with your answer" (then phase 2 starts by reading them,
     and stops again if there's a NEW FAIL),
   - changed expectations not committed yet (the scan batch's `pending`): each
     as was -> now and why, asked with the flags,
   - translations: how many keys missing / stale, per language, and that the
     translators are already running,
   - review findings, worst first, each with file:line and a proposed fix,
   - **a Russian-client look** (the user, 2026-12-22, after B134: a Russian
     player found half a letter on the campfire card after 5 weeks): ask for it,
     one line, optional like the in-game runs (never a FAIL, skipped when the
     user says so): "one look in Russian before this ships: the campfire card
     (hover a campfire) and the Cinematic options page, a shot of each". The
     offline check already covers the cut letters (utf8lint, the labs'' UTF-8
     watch, `lang=ruRU` Menu Lab); this one is only the game''s own font and
     drawing, which no offline run can show. Say when the last one was
     (Tools/tests/ or the user''s message) and that nothing in this release
     touched text cutting, if that''s so, so the user can skip it.
   - **checks the user put off** (2026-12-16): the "OPEN BEFORE A RELEASE"
     ledgers from the scan batch; for each, its section's lines (what to run,
     where), so the user can do them now or say to ship without; one line each
     (the secret probe's battleground, bubbles, loot names and tab hovers are
     the first),
   - bugs still open, priority 1 and 2 (the scan batch's list): one line each,
     and which of them this release fixes,
   - untracked files you'd leave out, and why,
   - What's new (step 7a): each drafted New features entry in full, or
     "no new feature in this release".
   Before asking, save the **review point**:
   `git rev-parse HEAD > <scratchpad>/review-point`, and the list of
   uncommitted files you reviewed (`git status --short > <scratchpad>/review-files`).
   **Then start the translators (step 11) in the background, in the same
   message as the question below**: the user's reading time is the longest
   idle stretch of the release, and the missing keys are known. (They write
   only `Locales/*.lua`, which step 9b ignores.)
   Ask with AskUserQuestion: each drafted New features entry its own
   question (add it, add it reworded: they say how, or leave it out); then
   for the flags that aren't "meant
   and told", one question per flag (up to 4 per call; more: the first 4,
   the rest listed and asked after) with its choices: keep it and tell
   players (a subject / What's new line), keep the old behavior for existing
   players (a once-only update or a gate), fix it, or leave it; then what to
   do with the release: fix the must-fix findings first (recommended when
   there are any), release as is (recommended when there are none), fix the
   others too, or stop. They may also reword subjects or drop
   things.
   **End the turn there** (with the notification). Never go on to phase 2
   in the same turn as the review.

## Phase 2: on the user's go-ahead

9. If the in-game runs were going at the review, read them first (step 3's
   "Reading results"). A NEW FAIL: show it and ask (fix it first, release
   anyway, or stop) before anything else, and end the turn there.
   Then step 9b's check (seconds; its audit, if anything landed, waits until
   the translators have ended: its subagents and theirs share the limit of 3),
   then apply any fixes the user agreed to while the translators finish (the
   keys of a flag or change the user reworded or dropped are a small follow-up
   pass, step 11). No step 3 re-run here: it runs once, after the fixes and
   translations are all in (step 11a).

9b. **What landed since the review.** In the release folder nothing lands:
   skip this step. On the fast path (step 1a), in C:\dev\Cinematic, other
   sessions keep working:
   `git log --oneline $(cat <scratchpad>/review-point)..HEAD` and the
   uncommitted files not in `review-files` (`Locales/` files the translators
   wrote don't count, nor do dev-only features). Nothing: carry on. Something:
   never a restart and never a silent stop. Audit only that
   (`python -I Tools/release-audit.py areas $(cat <scratchpad>/review-point) --out ...`
   and `impact <review point>`, subagents as in step 4 for its parts) and
   ask once, with buttons (the never-wait-silently rule): each commit or
   file with its subject and any finding, choices "include it" (committed
   ones are already on main: this is the only choice for them unless the
   release stops), "leave it out" (uncommitted: not staged), "stop the
   release". Run the prerelease again only when code that ships landed;
   the in-game runs only with `game`, and only when player code or their
   own files did.

9a. **Profile snapshots**, only when a fix or a landing changed a default a
    profile gets (the review's "built-in profiles' settings changed" lines, or
    the offline check failing after an edit): run
    `python -I Tools/offline/run.py Tools/offline/check.lua --update < /dev/null`
    once all code edits are done; step 11a's run is then the full re-run, which
    must end `0 problems`. The two `Tools/offline/profile-settings-*.txt` files
    go in the commit of the topic that changed the defaults (several topics:
    the last of them). If another session edits code after this, run 9a again
    before committing. Never push a release while the full run fails. With
    nothing changed in defaults, skip it: 11a covers the check.

10. **What's new**: write the New features entries the user said yes to at
    the review (step 7a's drafts, reworded as they asked) into Changelog.lua
    and esES.lua; they go in the matching topic's commit. Nothing to ask
    here. Only when a topic landed or was added since the review (step 9b,
    a fix in step 9) decide 7a for that topic alone, and ask its entry with
    9b's question. Step 7a covers every commit in step 13: never run
    whats-new again per commit.

11. **Translations, three subagents at once** (the user, 2026-12-10:
    written one language after another, ~146 keys x 9 languages was the
    slowest part and filled the conversation). Started at step 8's stop (or
    the fast path's first step), all in one message, in the background,
    general-purpose, three languages each: **deDE esES frFR**, **itIT koKR
    ptBR**, **ruRU zhCN zhTW**. Each is told:
    - edit only its three `Locales/<lang>.lua` files, in the release folder
      (give the full path), nothing else (the files are its own: no two
      agents ever touch the same one);
    - the missing and stale list: `python -I
      .claude/skills/release/translations.py --all` (its own languages'
      sections) and step 5's stale ones, with the hand-checked keys step 5
      found (`RegisterSubpage` names, `ns.TranslateFields` tables, keys
      built with `..`);
    - write every missing key in that language, under a comment naming the
      source file (as the files do now); for a stale key, move its
      translation onto the new English key (reworded to match) and delete
      the old line. Keep `%s`/`%d`, `|c...|r` color codes, `\n` and command
      words (/cine ...) as they are. Row labels on the Game Frames page stay
      under ~30 characters. American English is the source; match each
      file's existing words for the same game terms;
    - re-run the script until its languages print nothing missing, then
      luacheck + luacompile its three files;
    - report only: per language, keys written, stale moved, anything it
      couldn't place (one line each). No lists of what it wrote.
    While they run, the user answers the review and step 9's fixes (and 10)
    are made. When they and the fixes are done: a fix, a reworded or dropped
    change, or a landing that added, changed or removed `L["..."]` keys
    leaves a few missing or extra: run `--all` again and write those yourself
    (no new agents for a handful), then luacheck + luacompile the locale
    files. They go in the matching topic's commit (they're shared files:
    split by topic like any other).

11a. **One check re-run**, once the fixes, What's new and translations are
    all in (9a's `--update` first when it applies):
    `python -I Tools/prerelease.py --since $(cat <scratchpad>/review-point) --no-cleanup < /dev/null`
    in the background; **when any check failed in step 3, run
    `python -I Tools/prerelease.py --after-fail --no-cleanup < /dev/null` instead** ("After
    a failed check" below). It narrows itself: only the ~100 s fast gate when
    nothing but locale files, notes and docs changed; when no code of the
    player's copy did (tests, dev-only files, What's new), the non-Lua checks,
    what failed and the few Lua checks that changed; when player code did, all
    of it (reference.md). It says which and why in its first lines. Nothing
    changed at all since step 3: skip it.
    **Ask for the changed expectations now, not at the commit** (2026-12-29:
    v2.1.71, v2.1.73 and v2.1.79 each stopped for one at step 13): in the same
    message as the run, `python -I Tools/audit.py pending`; each line the
    review didn't already settle goes in one AskUserQuestion (was -> now, and
    why), with the PushNotification, while the run goes on. Each yes is an
    `Expectation-changed:` line in its topic's commit; a no is a fix.
    While it runs, prepare step 13: the staged file list per topic and the
    -U3 patch files for split files (nothing staged yet).

13. **Commit** each planned topic in order. `git add <files>` only, never
   `-A` or `commit -a`. For a file split between topics, stage from HEAD plus
   that topic's hunks with context (-U3 patch file + `git apply --cached`),
   never `--unidiff-zero` (see the partial-staging memory). Before each
   commit, check the staged copies:
   `git checkout-index -a --prefix=<scratchpad>/staged/` then luacompile the
   staged `.lua` files, and read `git diff --cached --stat`.
   **Quick checks on the commits the checks already covered** (the user's OK,
   2026-11-30, widened 2026-12-17): when the last passing run (step 3, or
   11a's) was on exactly the tree being committed (nothing edited since), every
   topic commit runs `CINE_QUICK_CHECKS=1 git commit ...` (the hook then runs
   luacheck and the compile of that commit's files, and the TOCs: ~5 s); the
   full hook would only repeat the run that just passed. If code changed since
   the last passing run (an edit after 11a, a late landing), every commit runs
   with `CINE_FULL_CHECKS=1` (the whole release; without it the hook checks
   only what that one commit touches). The fast path keeps its own rule (step
   1a). A fix card staged in any commit still gets its matrices (the hook runs
   them in both modes). Commit messages
   have no Co-Authored-By line (the addon page says it's AI developed). On the fast path: if something changed in the working tree
   since the review (another session still working), list it and ask whether
   it goes in.

14. **Push and tag**, from the release folder, in one atomic push (never a tag
    out without its commits). **The game versions first, every release** (the
    fast path and quick too: they skip the other checks, and a patch can come
    out after a checkup). It reads the committed files; the tag is made only on
    exit 0, else "A new game version" below:
    ```
    python -I Tools/game-versions.py --ref HEAD && git tag -a vX.Y.Z -m "vX.Y.Z"
    git push --atomic origin release/vX.Y.Z:main vX.Y.Z
    ```
    (The fast path, and quick: `git push --atomic origin main vX.Y.Z`.)
    Refused because `origin/main` moved (something was pushed from here
    meanwhile): never force it. Say what was pushed and ask.
    The "Package and release" workflow builds it and uploads to CurseForge
    and GitHub releases (`gh` isn't installed). Give the user the link
    https://github.com/sapo-wow-dev/Cinematic/actions to watch it. Then
    step 15 (the bug list is /cleanup's).

    **If the workflow can't run** (GitHub down again): tag locally
    (the same first line, game versions and tag), then
    `python -I Tools/build-zip.py vX.Y.Z` builds
    `Release/Cinematic-vX.Y.Z.zip` from the tag, like the packager. The user
    uploads it on CurseForge (Files > Add File): display name `vX.Y.Z`,
    Release, the same game versions as the last file, and the changelog:
    the script also writes `Release/changelog-vX.Y.Z.md`; tell the user to
    paste it into the Changelog box with type Markdown (left empty, the file
    has no changelog on CurseForge or in its app). The Discord post
    doesn't go out this way. Step 14a is then `land --not-pushed` (it keeps
    the zip and the changelog).

14a. **Land it in main** (not on the fast path): `cd` back to
    C:\dev\Cinematic, then `python -I Tools/release-folder.py land`. It
    writes nothing unless everything merges, and keeps the files as they were
    before under `refs/release-backup/vX.Y.Z/`.
    - `CONFLICT`: the user, or another session, changed the same lines here.
      Read both sides and edit the marked file it names, so that both changes
      stay, then run `land` again. Two changes that can't both stay: ask the
      user, showing both. A picture or a deleted file: ask, then
      `--take-main <path>` or `--take-release <path>`.
    - "edited while merging": another session just saved a file; run it again.
    - `MERGED <file>`: edits from both sides are now in one file. luacheck and
      luacompile those `.lua` files, and read each one's `git diff`: two edits
      can merge cleanly and still not fit together. The release is out either
      way: a problem here is the next one's.
    - `main` had commits of its own: it's now a merge, not pushed; it goes out
      with the next push.
    Then add the findings left for later to the bug list (step 4).

15. **Report**: the version, the commits (`git log --oneline <prev tag>..`),
    the priority 1 and 2 bugs still open, the findings left for /cleanup,
    the last tag /cleanup finished for (`Tools/.cache/cleanup-tag`; older
    than the previous tag: say its checks haven't run since),
    what came back into C:\dev\Cinematic (files, any merged with newer edits),
    what's left uncommitted, if anything, and the timeline
    (`python -I Tools/release-log.py show vX.Y.Z`: work and waiting; a
    fast-path release over 5 min of work: say which step took it). If a commit answers a GitHub
    issue, offer a short draft reply for it and leave the issue open.
    Then drop the checkups' snapshot refs (the new tag is the next base):
    `git for-each-ref --format="%(refname)" refs/checkups | xargs -r -n1 git update-ref -d`.
    **Then start /cleanup in its own session** (the user, 2026-12-19):
    `mcp__ccd_session__start_session`, `user_asked`, fresh, this folder
    (`use_worktree: false`), prompt `/cleanup vX.Y.Z` plus the findings left
    for it. Without that tool, tell the user to type `/cleanup`. The
    release is done either way; never wait for it.

## A new game version (B353)

A game version missing from the `.toc` files makes the game call Cinematic out
of date: it doesn't load for anyone without "Load out of date AddOns" ticked.
The user's own client has it ticked, so no test here shows it.
`Tools/game-versions.py` asks Blizzard's public list (every client, installed
here or not) and says:
- **`<number> is missing`** (exit 1): blocks the release.
  `python -I Tools/game-versions.py --fix` adds it to every `.toc` (older
  numbers stay). Commit it and go on. A live version with a new second part
  (12.1 -> 12.2) means a bigger patch: ask the user whether Cinematic has been
  played on it before saying it supports it.
- **`next version, expected: <number> is missing`** (exit 1, the same `--fix`,
  no asking: the user, 2026-12-31): the next patches' likely numbers are
  listed ahead, so a patch doesn't stop Cinematic from loading before we
  release. Bigger ones (12.2) too, though untested. Each release fills the
  list up again. Never a What's new line: listed isn't tested.
  At step 14, run `python -I Tools/prerelease.py --fast` after the commit.
- **`NOT CHECKED`** (exit 2): no answer for that client. Run it again once;
  still none, ask the user whether to go without it.
- **`coming:`**: a test realm has a newer version we don't list. Not a problem: one line in
  the review, so the user can add it before that patch is out.

## After a failed check (release and checkup)

A fix isn't done when the failed check passes; it's done when everything it
can reach passes too. Before anything is run again:

1. **Sort every failure**, not just the first: a real bug, a wrong check, a
   gap in the stand-in game, or a timeout from a busy PC (run alone, it
   passes). Each needs its cause read, not guessed.
2. **Audit each fix before making it**: what else reads or calls what changes,
   and which checks pin the old behavior (`python -I Tools/reach.py tests`).
   A fix to the stand-in or to a check gets the same look. A changed
   expectation still needs the user's OK.
3. **Make all the fixes as one batch**, then the cheap checks first (the
   changed tool's selftest, luacheck). Stop there if one fails.
4. **One run**: `python -I Tools/prerelease.py --after-fail < /dev/null`
   (in a release, add `--no-cleanup`), in the background: every check that failed plus every one the changes since
   the last run can reach (`--list` names them first). A change to
   `load.lua`, `wow.lua` or a `.toc` reaches everything; it says so.
5. Still a FAIL: back to 1 with the whole list. Never fix one and rerun.

## Quick release (`/release quick`)

For a fix that has to go out now. Typing `/release quick` is the go-ahead:
no review, no stop, no questions unless something below blocks it. Skipped
on purpose: the release code audit and player impact audit (steps 4, 4a),
translations, What's new. So the next plain release
audits from the last tag a reviewed release made, not the quick one: in
step 4 and 4a, pass that tag (`base <tag>`, then `areas <its line 1> --out ...`;
`impact <tag>`), and
say so in its review. The full
offline check still runs (step 2a): GitHub runs it on every push.

1. `main`, not behind `origin/main` (fetch first), identity `sapo` +
   `sapowowdev+git@gmail.com`: same as step 1 (one tool message). Next version = last tag's patch + 1 unless the
   words after `quick` give one.
2. **Only the checks that stop a broken load** (seconds): luacheck and
   `luacompile.py` on every changed or new `.lua`, started together with 2a.
   A failure here stops the release: show it, ask whether to fix it now.
   Never ship a file that won't load.
2a. **Full offline check** (plain `python -I Tools/prerelease.py < /dev/null`,
   no `--after-fast`: quick has no gate before it; in the background). Only
   "built-in profiles' settings changed": run it with `--update`, include
   the two snapshot files in the commit, name the changed settings in the
   report. Any other problem: show it and ask whether to fix it or ship
   anyway (nothing on GitHub re-checks it).
3. Untracked files: include `.lua`/`.tga`/locale/docs files that belong to
   the addon (a new `.lua` must be in a `.toc`); leave out anything that
   looks like scratch (`*.md` notes in the root, logs) and name it in the
   report.
4. **One commit** with everything: `git add <files>` (never `-A`), subject in
   the house style ("Area: what changed, for players", American English,
   dev-only work only in the body, no "Fixes #N"), no Co-Authored-By line.
5. Push, tag, push the tag (step 14, its game version check included, atomic; while GitHub is down, its manual
   zip instead), then report the version, the commit,
   the Actions link, and what was left out; start /cleanup as step 15 does.
   Mention that translations
   catch up in the next plain `/release`.
