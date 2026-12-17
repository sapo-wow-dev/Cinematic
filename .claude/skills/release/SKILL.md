---
name: release
description: The user typed /release. After a /checkup with nothing changed since, only commit by its plan, push and tag (under 5 min). Otherwise gather everything uncommitted in C:\dev\Cinematic, run the checks, audit all shipped code since the last release (one subagent per area) and raise every change existing players could notice as a flag for the user, review it with the missing translations, and stop for the user's review; on their go-ahead, commit it in player-readable commits, push, tag the next version and push the tag (the GitHub Action uploads to CurseForge).
argument-hint: "[quick] [game] [version, default next patch] [anything to leave out or note]"
disable-model-invocation: true
---

# /release

A release takes **everything uncommitted** in C:\dev\Cinematic (on `main`):
here, other sessions' work is the user's own work and is included, unless the
user's words after /release leave something out. Two phases with a hard stop
between them: nothing is committed, pushed or tagged until the user says go.

Two modes, picked by the first word after /release:
- **`/release`** (no mode word): the two phases below, translations
  included (steps 5 and 11). There is no `full` mode any more (the user,
  2026-12-10): translations are part of every release, and releases don't
  touch the guidebook (`docs/`); the user updates it themselves.
- **`/release quick`**: skips almost all of it: see "Quick release" at the end.

The in-game `/cine prerelease` runs are optional (step 3); `game` anywhere
after /release asks for them this time.

Three rules for the whole release (from timing past ones, 2026-11-30):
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

## Phase 1: gather, check, review (no commits)

1. **Where things stand.**
   - `git branch --show-current` must be `main`; `git fetch origin` and check
     `main` isn't behind `origin/main` (if it is, stop and say so).
   - `git config user.name` / `user.email` must be `sapo` and
     `sapowowdev+git@gmail.com` (the public identity: the plus address is
     meant), never the real name or the personal Gmail (see the
     public-identity memory).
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
     (then the next one, and say so). Do steps 5 and 11 first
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

2. **Untracked files.** For each new file decide: part of the release, a dev
   tool, or junk. A new `.lua` must be listed in `Cinematic.toc` and/or
   `CinematicDev.toc` or it never loads. Dev-only ones (only in
   CinematicDev.toc) must be under `ignore:` in `.pkgmeta`; new Tools/Media
   files are already covered by its folder entries. New `Textures/*.tga` need
   only a /reload in game. Anything that looks like scratch output, ask.

2a. **Fast gate first** (the user, 2026-12-17: audit last; checks took 46 +
   37 min, run twice, v2.1.63): `python -I Tools/prerelease.py --fast < /dev/null`
   (~100 s: luacheck, compile, TOCs, offline check, game settings, bug list,
   expectations changed). Anything red here is fixed before the long run
   starts: a fix after it is the thing that makes the long run stale. The
   order of phase 1 is now: this gate, step 3's main run, **then** the code
   audit (step 4) and flags (4a) on the code that run checked, then the review.

3. **Checks.** All the offline ones in one go (run it in the background,
   stdin from /dev/null; its last lines say how long it took and its three
   longest checks). It runs as many at a time as the PC has cores, longest
   first (the fix cards' matrices start first beside them, keeping half the
  cores, since 2026-12-17; a start waits while the PC has under 4 GB free),
  and keeps the last tag's runs between runs (Tools/runcache.py), so
   the first run after a new tag is the slow one and a re-run after fixes
   (step 9) is quicker. `CINE_NOCACHE=1` runs everything from scratch.
   Its output goes to a file (`> <scratchpad>/prerelease.txt`); read back
   only `grep -v "^PASS"` of it (the FAIL lines and the summary):
   `python -I Tools/prerelease.py < /dev/null`
   It runs luacheck, the Lua 5.1 compile of every file, check-toc, the full
   offline check, the settings sweep on the stand-in game (both clients,
   against `Tools/offline/sweep-baseline-<client>.txt`), and every
   once-only update on the user's own saved settings; then it reads the last
   in-game `/cine prerelease` runs from the saved settings. It must end
   `prerelease: all passed`. Each FAIL line is a finding.
   - **In-game runs are optional** (the user, 2026-11-30: "dont need to run
     it every release"). Don't hand over `/cine prerelease` and don't wait
     for it. The prerelease line just says when each client last ran it
     (or "never") and whether that run is of this code; a stale or missing
     run is never a FAIL and never a finding. Two cases still count:
     - **`/release game`** (the word `game` after /release): the user wants
       them this time. Right after starting the offline run, give the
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
   - **Test logs and ledgers** (not in `/release quick`): run
     `python -I .claude/skills/test/read_log.py` first, so every saved test
     log is archived before a run clears it, and look at its FAIL counts.
     Then `grep -l "| open |" Tools/tests/*.md`: a ledger with open
     questions is a feature in this release that was never proved in game.
     A feature in the diff with no ledger and no in-game test run since its
     last code change is "untested in game". Each goes in the review with
     the one test-kit run (/test skill) that would settle it.
   - Test kit: `Dev/TestKit.lua` and every kit test are dev-copy only. A
     `Dev\` line in Cinematic.toc, or player code calling `ns.TestKit`, is a
     finding (check-toc and the packaged build would ship it).
   - **Game settings (CVars) put back** (the "game settings" line,
     `Tools/cvarcheck.py`). USER RULE (2026-12-12): anything we touch gets put
     back, and a new one is flagged. Every game setting the shipped code names
     and every write of one is in `Tools/cvars-owned.txt` with how the
     player's own gets back; a new one FAILs and blocks the release. First
     answer: write it through `ns.CVarSet` or `ns.SaveCVar` (put back at
     logout by themselves). Code that writes on its own gives it back at
     logout too (`ns.OnLogout`) and gets a writer in
     `Tools/offline/cvarputbackmatrix.lua`. `player` (stays on purpose) needs
     the user's OK. Never list one just to pass. `python -I
     Tools/cvarcheck.py new` prints the missing lines.
   - A NEW line in an offline sweep: a setting erroring on the stand-in. A
     real error is a finding; stand-in noise (a stub's nil) is saved with
     `python -I Tools/offline/run.py Tools/offline/sweep.lua <client> --update`
     in phase 2, with the user's OK.
   - **Fix cards and changed expectations** (the audit kit, /audit skill):
     the "fix cards' matrices" line FAILs on a matrix cell that changed
     since the last tag with no card declaring it (a later change broke a
     neighbor an audit pinned) or a cell its test pins differently: each is
     a finding. To find which commit changed a failing cell, `python -I
     Tools/reach.py tests --base <c>^ --new <c> --run` on the commits that
     reach the failing matrix names it (no hand-made bisect scripts). The "expectations changed" line lists every offline check,
     ledger answer or engine rule changed since the tag and whether its
     commit had the user's OK: one with NO OK is a finding (ask the user).
   - **Existing players** (the "upgrade check" line). USER RULE
     (2026-12-12): existing players' settings don't change unless we
     specifically migrate them. Any change not named in
     `Tools/upgrade-declared.txt` is a FAIL, and a FAIL here blocks the
     release like any other. First answer: keep the player's value (a
     once-only update covering `db.profiles` too). Only a change that's
     meant, with the user's OK, gets a line in that file (its header has the
     format); never add one just to pass. An `UPDATE` line (a new once-only
     update) is declared after reading the update in full, saying what it
     does to live settings and saved profiles: the sample players can't hold
     every value it may rewrite. The check sees saved values, not code that
     reads the same value another way: that's for the code audit (step 4).
     `Tools/upgrade-check.py` loads the last tag's code and this release's
     on the same saved settings (a player on the last release with no
     changes and a saved copy of every profile, one who flipped every on/off
     setting, one who moved every number, and the user's own
     Cinematic.lua) and lists what the update changes for them. Players
     notice and complain when what they see changes on its own ("every
     time I update, the zone text changes"), so each line gets a verdict in
     the review: **meant** (say what the player sees, and that the commit
     subject tells them) or a **finding** (with the fix). What each means:
     - `CHANGED ... (saved profiles: ...)`: a changed default or built-in
       value reaches saved profiles, which hold only what differs from their
       base. The fix: a once-only update that writes the old value into them
       (Migrations.lua's `ChatScenesOffForOld` is the pattern).
     - `CHANGED`: an update rewrites a saved value. On the flipped player
       it overrode their own choice: a finding unless the old value can't
       work any more. The fix: change only values still at the old default.
     - `NEW ON`: a new feature on for existing players. Fine when it's a
       split of something they had on (nothing they see changes); a
       finding when it adds something to their screen they never asked
       for (the New zone card, v2.1.14): start it off for existing players
       (a once-only update) or say so in the subject and What's new.
     - `NEW ... (new installs get X)`: existing players start differently
       from new installs: say which and why.
     - `DROPPED` / `TYPE`: a renamed or retyped setting with no update
       carrying the old value over: the player's choice is lost. A finding.
     - `DEFAULT`: new installs only; existing players keep the old one. A
       finding when the change is a fix that players should get too.
     - `RELOAD`: a value that changes again at every load: a finding.
     - `FALLBACK`: a code default (`db.x or 12`) changed in the diff:
       players who never set it see the new one at once.
     Run alone for the full list: `python -I Tools/upgrade-check.py`
     (`<old ref> [<new ref>]` to check any two versions).
   - Lines starting with `(`: check the line before isn't an expression
     statement (WoW's Lua 5.1 "ambiguous syntax"). The script doesn't.
   - The offline check alone, if needed:
     `python -I Tools/offline/run.py Tools/offline/check.lua < /dev/null`
     (GitHub's Checks workflow is manual-only since 2026-11-11, so this is
     the only place it runs.) It must end `profile modules: 0 problems`. Never the per-client runs
     (`check.lua forever Cinematic.toc`) instead: they skip the comparison
     against `Tools/offline/profile-settings-<client>.txt`, which is how four
     releases in a row (v2.0.23-v2.0.26) went out red on GitHub.
   - "built-in profiles' settings changed": a default a profile gets changed.
     Show the was/now lines in the review and say which change in the diff
     caused each. If they're meant, phase 2 saves them (step 9a); if one
     isn't, it's a finding.
   - "setting ids: <page> | <label> has no id": a checkbox, slider or number
     box players can't be sent to with `/cine find`. A finding: the fix is
     its setting's key (a `{ key = "...", get, set }` field, or
     `settingKey`), or `noSettingId = true` where it has no one setting (a
     theme's, a row's or a wheel's value).
   Fix nothing yet; failures go in the review.

4. **Release code audit: last tag -> this release** (not in `/release quick`).
   The whole release, not only what's uncommitted: commits made between
   releases were never reviewed by one. **Checkups first**:
   `python -I Tools/release-audit.py base` prints (line 1) where to start:
   the end of the last `/checkup` since the tag (its commits and the
   uncommitted work it read were already read and decided: the end is a
   snapshot of the whole tree, so `areas` from it shows only what came
   after), else the tag; then what checkups left open. Say in
   the review which it is. Only what ships counts:
   `python -I Tools/release-audit.py areas <base> --out <scratchpad>/release-audit`
   writes one diff per area (a big area in parts), with the commits since
   the tag that touched it at the top. Its last line counts the shipped
   lines. **A small release (under ~150 shipped lines in all): read the
   diffs yourself**, with the same brief as below, while step 3 runs; a
   subagent costs more than it finds there (v2.1.40's dry run: 1 part, +3
   -1). Otherwise start subagents, all in one message, **at most 3**
   (user rule: 2-3 things in parallel, never more): with more parts than
   that, give each subagent several parts so the count stays at 3
   (general-purpose; started when step 3's main run has ended, so they read
   the code it checked, 2026-12-17), each told:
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
   **Use the wait** (v2.1.49: 20 min here, then 19 more on What's new
   later): while step 3's main run goes, do steps 4a's impact scan, 5, 7 and
   7a yourself (none reads the code the run checks), and while the subagents
   read, finish them, so the review (step 8) is ready the moment their
   reports land. Only 4a's merge into flags waits for their notes.
   Check each reported finding yourself (read the code) before it goes in
   the review: drop what doesn't hold. A fix the user picks goes through
   the /audit skill (a card, its own commit) when it changes behavior;
   step 9.

4a. **Player impact audit** (not in `/release quick`). Everything an update
   could change for players who already have the addon, from three places:
   - the upgrade check (step 3: their saved settings);
   - the player impact scan (step 3's line, alone:
     `python -I Tools/release-audit.py impact`): `LABEL GONE` (an option,
     page or message renamed or removed: guides, `/cine find`, what they
     learned), `PAGE`, `COMMAND`, `BINDING` (a gone one loses their key),
     `CVAR` (a game setting Cinematic now touches or stops touching, or a new
     write of one: say in the flag how the player's own gets back), `TOC`,
     `HOOK` (a new hook on a game frame: taint, other addons), `LOAD` (more
     busy-event handlers or OnUpdates: CPU in fights and cities);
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

5. **Translations**. Missing:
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
   `ns.TranslateFields`. Count what's missing; it's written in phase 2.

6. (Removed 2026-12-10: the guidebook is no longer part of a release.)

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
   - translations: how many keys missing / stale, per language,
   - review findings, worst first, each with file:line and a proposed fix,
   - **checks the user put off** (2026-12-16): `grep -l "OPEN BEFORE A RELEASE" Tools/tests/*.md`;
     for each ledger, its section's lines (what to run, where), so the user can
     do them now or say to ship without; one line each (the secret probe's
     battleground, bubbles, loot names and tab hovers are the first),
   - bugs still open, priority 1 and 2 (`python -I Tools/bugs.py list --p 1,2`):
     one line each, and which of them this release fixes,
   - untracked files you'd leave out, and why,
   - What's new (step 7a): each drafted New features entry in full, or
     "no new feature in this release".
   Then ask with AskUserQuestion: each drafted New features entry its own
   question (add it, add it reworded: they say how, or leave it out); then
   for the flags that aren't "meant
   and told", one question per flag (up to 4 per call; more: the first 4,
   the rest listed and asked after) with its choices: keep it and tell
   players (a subject / What's new line), keep the old behavior for existing
   players (a once-only update or a gate), fix it, or leave it; then what to
   do with the release: fix the findings first (recommended when there are
   any), release as is, or stop. They may also reword subjects or drop
   things. Before asking, save the **review point**:
   `git rev-parse HEAD > <scratchpad>/review-point`, and the list of
   uncommitted files you reviewed (`git status --short > <scratchpad>/review-files`).
   **End the turn there** (with the notification). Never go on to phase 2
   in the same turn as the review.

## Phase 2: on the user's go-ahead

9. If the in-game runs were going at the review, read them first (step 3's
   "Reading results"). A NEW FAIL: show it and ask (fix it first, release
   anyway, or stop) before anything else, and end the turn there.
   Then step 9b's check (seconds; its audit, if anything landed, comes
   first, since its subagents and the translators share the limit of 3),
   then **start the translators** (step 11) in the background, then apply
   any fixes they agreed to while they work. No step 3 re-run here: it runs
   once, after the fixes and translations are all in (step 11a).

9b. **What landed since the review** (other sessions keep working):
   `git log --oneline $(cat <scratchpad>/review-point)..HEAD` and the
   uncommitted files not in `review-files`. Nothing: carry on. Something:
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

9a. **Profile snapshots**: once all code edits are done, run
    `python -I Tools/offline/run.py Tools/offline/check.lua --update < /dev/null`,
    then the full run again: it must end `0 problems`. The two
    `Tools/offline/profile-settings-*.txt` files go in the commit of the
    topic that changed the defaults (several topics: the last of them).
    If another session edits code after this, run 9a again before
    committing. Never push a release while the full run fails.

10. **What's new**: write the New features entries the user said yes to at
    the review (step 7a's drafts, reworded as they asked) into Changelog.lua
    and esES.lua; they go in the matching topic's commit. Nothing to ask
    here. Only when a topic landed or was added since the review (step 9b,
    a fix in step 9) decide 7a for that topic alone, and ask its entry with
    9b's question. Step 7a covers every commit in step 13: never run
    whats-new again per commit.

11. **Translations, three subagents at once** (the user, 2026-12-10:
    written one language after another, ~146 keys x 9 languages was the
    slowest part and filled the conversation). Started from step 9 (or the
    fast path), all in one message, in the background, general-purpose,
    three languages each: **deDE esES frFR**, **itIT koKR ptBR**, **ruRU
    zhCN zhTW**. Each is told:
    - edit only its three `Locales/<lang>.lua` files, nothing else (the
      files are its own: no two agents ever touch the same one);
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
    While they run, do step 9's fixes (and 10). When they and the fixes are
    done: a fix that added `L["..."]` keys leaves a few missing: run
    `--all` again and write those yourself (no new agents for a handful),
    then luacheck + luacompile the locale files. They go in the matching
    topic's commit (they're shared files: split by topic like any other).

11a. **One check re-run**, once the fixes, What's new and translations are
    all in: first 9a's `--update` when a fix changed defaults (its full run
    is this re-run), then
    `python -I Tools/prerelease.py --since $(cat <scratchpad>/review-point) < /dev/null`
    in the background (since 2026-12-17: it runs only the ~100 s fast gate
    when nothing but locale files, notes and docs changed since the review,
    and all of step 3 otherwise; it says which and why in its first lines).
    Nothing changed at all since step 3: skip it. While it runs, prepare step 13: the
    staged file list per topic and the -U3 patch files for split files
    (nothing staged yet).

12. (Removed 2026-12-10: the guidebook is no longer part of a release.)

13. **Commit** each planned topic in order. `git add <files>` only, never
   `-A` or `commit -a`. For a file split between topics, stage from HEAD plus
   that topic's hunks with context (-U3 patch file + `git apply --cached`),
   never `--unidiff-zero` (see the partial-staging memory). Before each
   commit, check the staged copies:
   `git checkout-index -a --prefix=<scratchpad>/staged/` then luacompile the
   staged `.lua` files, and read `git diff --cached --stat`.
   **Quick checks on every commit but the last** (the user's OK,
   2026-11-30): prerelease just passed on this code, so the topic commits
   before the last one run `CINE_QUICK_CHECKS=1 git commit ...` (the hook
   then runs luacheck and the compile of that commit's files, and the
   TOCs: ~5 s), and the last commit runs the full hook on the whole release:
   `CINE_FULL_CHECKS=1 git commit ...` (without it the hook checks only what
   that one commit touches). A fix card staged in any commit still
   gets its matrices (the hook runs them in both modes). If code changed
   since the prerelease run (a fix in step 9, a landing in 9b) and step 3
   wasn't re-run, every commit runs with `CINE_FULL_CHECKS=1`. Commit messages
   have no Co-Authored-By line (the addon page says it's AI developed). If something changed in the working tree
   since the review (another session still working), list it and ask whether
   it goes in.

14. **Push and tag**:
    ```
    git push origin main
    git tag -a vX.Y.Z -m "vX.Y.Z"
    git push origin vX.Y.Z
    ```
    The "Package and release" workflow builds it and uploads to CurseForge
    and GitHub releases (`gh` isn't installed). Give the user the link
    https://github.com/sapo-wow-dev/Cinematic/actions to watch it.

    **If the workflow can't run** (GitHub down again): tag locally
    (`git tag -a vX.Y.Z -m "vX.Y.Z"`), then
    `python -I Tools/build-zip.py vX.Y.Z` builds
    `Release/Cinematic-vX.Y.Z.zip` from the tag, like the packager. The user
    uploads it on CurseForge (Files > Add File): display name `vX.Y.Z`,
    Release, the same game versions as the last file, and the changelog:
    the script also writes `Release/changelog-vX.Y.Z.md`; tell the user to
    paste it into the Changelog box with type Markdown (left empty, the file
    has no changelog on CurseForge or in its app). The Discord post
    doesn't go out this way.

14b. **Warm the next release's old side** (2026-12-17, every release, quick and
    fast path too), right after the tag is pushed, in the background:
    ```
    python -I Tools/audit.py warm vX.Y.Z > <scratchpad>/warm.txt
    ```
    It keeps the new tag's old-code run of every fix card's matrix
    (Tools/runcache.py, three at a time, only the missing ones), so the next
    release's first prerelease run doesn't pay about 570 s for them. Never
    wait for it and never start it beside another offline check run (the
    three-at-a-time rule); its last line says how many were kept. A failed or
    skipped warm costs only that time at the next release. Don't mention it
    in the report unless it errored.

14a. **The bug list** (`Tools/bugs.md`, the user, 2026-12-12; every release,
    quick and fast path too), once the tag is pushed, so it never holds the
    release up:
    - each listed bug this release's commits fixed:
      `python -I Tools/bugs.py fixed <id> <commit>` (the "fixed uncommitted"
      rows now have one; the plan names their ids). After a release with no
      checkup, also `fixes <prev tag>` and the release audit's findings, as
      in the checkup skill's step 8;
    - `python -I Tools/bugs.py ship vX.Y.Z`: bugs fixed in the tag go to "Fix
      shipped" (a player reported it) or Closed. Read the rows it says
      stay: a fix that is in the release under another hash gets its own,
      then `ship` again;
    - commit `Tools/bugs.md` alone, `Dev: bug list, vX.Y.Z`, with the
      full hook. Don't push it: it goes out with the next push.

15. **Report**: the version, the commits (`git log --oneline <prev tag>..`),
    the bugs it shipped fixes for and the priority 1 and 2 ones still open,
    what's left uncommitted, if anything, and the timeline
    (`python -I Tools/release-log.py show vX.Y.Z`: work and waiting; a
    fast-path release over 5 min of work: say which step took it). If a commit answers a GitHub
    issue, offer a short draft reply for it and leave the issue open.
    Then drop the checkups' snapshot refs (the new tag is the next base):
    `git for-each-ref --format="%(refname)" refs/checkups | xargs -r -n1 git update-ref -d`.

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
   `sapowowdev+git@gmail.com`: same as step 1. Next version = last tag's patch + 1 unless the
   words after `quick` give one.
2. **Only the checks that stop a broken load** (seconds): luacheck and
   `luacompile.py` on every changed or new `.lua`. A failure here stops the
   release: show it, ask whether to fix it now. Never ship a file that won't
   load.
2a. **Full offline check** (step 3's command, in the background). Only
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
5. Push, tag, push the tag (step 14; while GitHub is down, its manual
   zip instead), the bug list (step 14a, without `fixes`), then report the version, the commit,
   the Actions link, and what was left out. Mention that translations
   catch up in the next plain `/release`.
