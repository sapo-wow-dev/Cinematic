# /release reference: what each check line means

Read only the part for a line that appeared (moved out of SKILL.md 2026-12-17
so a release doesn't carry it in context every run).

## Test kit

`Dev/TestKit.lua` and every kit test are dev-copy only. A `Dev\` line in
Cinematic.toc, or player code calling `ns.TestKit`, is a finding (check-toc and
the packaged build would ship it).

## Game settings (CVars) put back (the "game settings" line, `Tools/cvarcheck.py`)

USER RULE (2026-12-12): anything we touch gets put back, and a new one is
flagged. Every game setting the shipped code names and every write of one is in
`Tools/cvars-owned.txt` with how the player's own gets back; a new one FAILs
and blocks the release. First answer: write it through `ns.CVarSet` or
`ns.SaveCVar` (put back at logout by themselves). Code that writes on its own
gives it back at logout too (`ns.OnLogout`) and gets a writer in
`Tools/offline/cvarputbackmatrix.lua`. `player` (stays on purpose) needs the
user's OK. Never list one just to pass. `python -I Tools/cvarcheck.py new`
prints the missing lines.

## A NEW line in an offline sweep

A setting erroring on the stand-in. A real error is a finding; stand-in noise
(a stub's nil) is saved with
`python -I Tools/offline/run.py Tools/offline/sweep.lua <client> --update` in
phase 2, with the user's OK.

## Fix cards and changed expectations (the audit kit, /audit skill)

The "fix cards' matrices" line runs the cards new or changed since the last
tag, or naming a test that was (every card: `python -I Tools/audit.py
prerelease --all`, only when the user asks or on their own). It FAILs on a matrix cell that changed since the
last tag with no card declaring it (a later change broke a neighbor an audit
pinned) or a cell its test pins differently: each is a finding. To find which
commit changed a failing cell, `python -I Tools/reach.py tests --base <c>^
--new <c> --run` on the commits that reach the failing matrix names it (no
hand-made bisect scripts). The "expectations changed" line lists every offline
check, ledger answer or engine rule changed since the tag and whether its
commit had the user's OK: one with NO OK is a finding (ask the user).

## Existing players (the "upgrade check" line)

USER RULE (2026-12-12): existing players' settings don't change unless we
specifically migrate them. Any change not named in
`Tools/upgrade-declared.txt` is a FAIL, and a FAIL here blocks the release
like any other. First answer: keep the player's value (a once-only update
covering `db.profiles` too). Only a change that's meant, with the user's OK,
gets a line in that file (its header has the format); never add one just to
pass. An `UPDATE` line (a new once-only update) is declared after reading the
update in full, saying what it does to live settings and saved profiles: the
sample players can't hold every value it may rewrite. The check sees saved
values, not code that reads the same value another way: that's for the code
audit (step 4). `Tools/upgrade-check.py` loads the last tag's code and this
release's on the same saved settings (a player on the last release with no
changes and a saved copy of every profile, one who flipped every on/off
setting, one who moved every number, and the user's own Cinematic.lua) and
lists what the update changes for them. Players notice and complain when what
they see changes on its own ("every time I update, the zone text changes"), so
each line gets a verdict in the review: **meant** (say what the player sees,
and that the commit subject tells them) or a **finding** (with the fix). What
each means:
- `CHANGED ... (saved profiles: ...)`: a changed default or built-in value
  reaches saved profiles, which hold only what differs from their base. The
  fix: a once-only update that writes the old value into them (Migrations.lua's
  `ChatScenesOffForOld` is the pattern).
- `CHANGED`: an update rewrites a saved value. On the flipped player it
  overrode their own choice: a finding unless the old value can't work any
  more. The fix: change only values still at the old default.
- `NEW ON`: a new feature on for existing players. Fine when it's a split of
  something they had on (nothing they see changes); a finding when it adds
  something to their screen they never asked for (the New zone card, v2.1.14):
  start it off for existing players (a once-only update) or say so in the
  subject and What's new.
- `NEW ... (new installs get X)`: existing players start differently from new
  installs: say which and why.
- `DROPPED` / `TYPE`: a renamed or retyped setting with no update carrying the
  old value over: the player's choice is lost. A finding.
- `DEFAULT`: new installs only; existing players keep the old one. A finding
  when the change is a fix that players should get too.
- `RELOAD`: a value that changes again at every load: a finding.
- `FALLBACK`: a code default (`db.x or 12`) changed in the diff: players who
  never set it see the new one at once.

Run alone for the full list: `python -I Tools/upgrade-check.py`
(`<old ref> [<new ref>]` to check any two versions).

## Other lines

- Lines starting with `(`: check the line before isn't an expression statement
  (WoW's Lua 5.1 "ambiguous syntax"). The script doesn't.
- The offline check alone, if needed:
  `python -I Tools/offline/run.py Tools/offline/check.lua < /dev/null`
  (GitHub's Checks workflow is manual-only since 2026-11-11, so this is the
  only place it runs.) It must end `profile modules: 0 problems`. Never the
  per-client runs (`check.lua forever Cinematic.toc`) instead: they skip the
  comparison against `Tools/offline/profile-settings-<client>.txt`, which is how
  four releases in a row (v2.0.23-v2.0.26) went out red on GitHub.
- "built-in profiles' settings changed": a default a profile gets changed. Show
  the was/now lines in the review and say which change in the diff caused each.
  If they're meant, phase 2 saves them (step 9a); if one isn't, it's a finding.
- "setting ids: <page> | <label> has no id": a checkbox, slider or number box
  players can't be sent to with `/cine find`. A finding: the fix is its
  setting's key (a `{ key = "...", get, set }` field, or `settingKey`), or
  `noSettingId = true` where it has no one setting (a theme's, a row's or a
  wheel's value).

## How `prerelease.py --since` narrows (step 11a)

It runs only the ~100 s fast gate when nothing but locale files, notes and docs
changed since the ref. Otherwise it runs every check that isn't a Lua run
(luacheck, the compile, the upgrade check, the kits, the scanners, the updates
on your saved settings) and, of the Lua checks, only those `Tools/reach.py`
says the change can reach: a changed line in a function the check called, a
changed script or a Tools file its text names, a check with no map yet, a
function it called that changed since the map was built. The fix cards'
matrices likewise (`reach.py cards --since`). A changed baseline or helper no
check names, an .xml, a .toc line that isn't a file, or no map (format 2): all
of step 3. It says which and why in its first lines;
`python -I Tools/reach.py since <ref>` lists each check it would run and why,
without running any. The map is `Tools/.cache/reach.json`: build it once after
a release's step 3 passes (`python -I Tools/reach.py build --all`, 3 runs at a
time, hours; ask the user first) and refresh with `build --all --stale` when
`since` runs most of the checks because of "changed since the map was built".
