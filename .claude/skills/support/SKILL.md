---
name: support
description: The user typed /support, or said "support" and pasted a player's comment, GitHub issue, Discord message, screenshot (of a comment or of the game) or /cine log output, or asked what's going on with a player's problem. Investigates the player's problem against the code they actually run (their version, client, other addons), and drafts a short reply with exact /cine find commands and the version a fix is in; fixes only after the user's OK.
argument-hint: "[pasted player message, issue, or /cine log; or just images]"
---

A player has a problem. The goal is the same quality of answer for every
player: **investigate, never assume**. The code changes every day, and so do
other addons, so memories and past replies are leads to check, not answers.

Two phases with a hard stop between them, as in /addon-support: **phase 1
investigates and drafts; nothing is fixed, committed, posted or closed until
the user says so.**

## Phase 1: investigate

### 1. Intake

- The input may be text, one or more images, or both. Read every image: a
  comment's text, or the game's screen (which frames, which client's look).
  Several images are one case.
- **Cut off?** ("Read more", "...", a screenshot's edge, a sentence that
  stops.) Say so first and ask the user for the rest; if going on anyway, mark
  which parts rest on a guess.
- Pull out what's given: **client** (WoW Forever, retail, Classic Era),
  **Cinematic version**, **other addons** (and their versions), what they did,
  what they expected, what they saw. A pasted `/cine log` has all of it: its
  first lines are the setup summary (version, game build, client, a `gamepad:`
  line (UI on/off, pad in use, GamePadEnable; added 2026-12-21, older logs
  lack it: ask), changed
  settings, other addons, errors this session).
- What's missing and could change the answer: ask. Either one short question
  to the user, or a line in the draft reply asking the player (almost always
  "type /cine log and paste what it shows", one command in one block). With
  no `/cine log` in the case, the reply asks for it (step 5). From a
  screenshot alone the client can often be told from the UI: say it's a guess.
- **Name the session** once the problem is read (before step 2), so the
  sidebar says what this case is. This matters most when the input is only
  images: the app's own title is then empty or generic ("Support", "image").
  Call `mcp__ccd_session_mgmt__set_session_title` with `session_id: "self"`
  (load it with ToolSearch `select:mcp__ccd_session_mgmt__set_session_title`
  if it's deferred). The title:
  - starts with `Support:`, then the problem in a few plain words, then
    the area or other addon if known, e.g. `Support: target frame stays
    hidden (ElvUI)`, `Support: Shoulder Cam jitters on mount`,
    `Support: Lua error in Plates/Style`
  - under about 50 characters, no player names or handles, no version
  - the client in brackets only when it decides the case (`[retail]`)
  If the text is cut off or the images don't say what's wrong, name it from
  what is visible (`Support: unknown frame overlap, Forever UI`) and rename
  once the cause is clear. If the app asks the user to approve (they set
  the title themselves), that's fine; if it declines, go on without it.

### 2. Check the code they actually run

- Latest release and what's changed since the player's version:

  ```
  python -I .claude/skills/support/fixed_in.py --since <their version> [area files...] [--grep word]
  ```

  Each commit is listed with the release it's in. This is where "already
  fixed" shows up. With no version from the player, compare with the latest
  release and say the version is unknown.
- Read the code **at their tag** when it differs from main:
  `git show v2.1.3:Path/File.lua` (or `git diff v2.1.3..HEAD -- <file>`).
  Never `git checkout`/`stash` in the repo (parallel sessions).
- The repo layout: area folders (Camera/, Plates/, Style/, UI/, Atmosphere/,
  QoL/, Support/ for other addons, Profiles/...); Core.lua has ns.DEFAULTS,
  Migrations.lua changes settings on update, Frames.lua has the HUD rows
  (ns.COMBAT_SHOW), Conflicts.lua the Addon Conflicts rows.
- Client gates: `ns.isRetail` / per-client hidden options. A Forever player
  must never be sent to a retail-only setting, or the reverse.
- Another addon involved: scan the installed copy
  (`python -I .claude/skills/addon-support/scan_addon.py <Addon>`) and read
  `Support/<Addon>.lua`. Note the installed addon's version: it may not be
  the player's. If it isn't installed, say so (ask the user to install it;
  never download it).
- Memories (hubs: Forever quirks, retail quirks, addon support, WoW API
  pitfalls): use them to know where to look, then check the code still says so.
- A stack (in their `/cine log`, a pasted error or a screenshot) with a
  frame in Blizzard's code (`Blizzard_*/...lua:N`): read the game's own code
  there before deciding it's ours, theirs or the game's:

  ```
  python -I .claude/skills/test/gamesource.py --at "<the stack>" --client <forever|retail>
  ```

  It prints each Blizzard file:line from that client's export
  (`<client>/BlizzardInterfaceCode`), with whether that file loads there and
  the lines around it. Use the player's client: a retail player's stack read
  in Forever's export (or the reverse) can point at the wrong line. The
  export is from the user's game build: a player on an older or newer build
  may have other line numbers, so check the function is the one the stack
  names. No export for their client: say so, read the code you can, and
  ask the user to export it (start with `-console`, then
  `exportInterfaceFiles code` at the character screen).

### 3. Find the cause

Put it in one of these, and say which:

- **(a) A setting does it**: point to it (step 4).
- **(b) Already fixed** in a newer release than theirs: they update (step 3b).
- **(c) A bug** still in main: file:line and the cause; offer the fix (phase 2).
- **(d) Another addon**: a clash or missing support; hand off to
  /addon-support, or an Addon Conflicts row.
- **(e) A game limit** (secret values in fights, protected frames, forbidden
  plates...): say plainly what the game doesn't let addons do, and any
  workaround.
- **(f) Can't tell yet**: first see whether we can test it ourselves (step
  4b); only when we can't, the one diagnostic for the player (step 5).

### 4b. Can we test it locally first?

Before asking the player for anything, check whether the user can reproduce
it here. The user has WoW Forever (main test client), retail and a gamepad,
and many addons are installed. A test the user runs settles it in one go,
and the player gets a fix instead of homework.

- **Client**: is the player's client one the user has? (Forever and retail
  yes; Classic Era only if `_classic_era_` is installed.)
- **Other addons**: is the addon installed for that client? Check
  `Interface/AddOns/<Addon>` under the client's folder (the scan_addon.py
  output says where and which version). If it isn't, say so (never download
  it).
- **Setup**: can the player's state be made here (class, zone, combat,
  settings from their `/cine log` or what they said)? A feature in a module or
  page that is off by default (Quality of Life: `loadQoL` is off for new
  installs, each helper off till its own switch is on) never runs unless the test
  turns it on and loads it first: the first two runs of B115 tested nothing
  because of that. Make the step abort when the feature's entry point is nil
  (`ns.ReloadOpenWindows`, `ns.ToggleTalentCalc`), as `charload` and `winscan` do.

Before planning any run, look up what we already know about the calls and
frames the problem touches: `python -I .claude/skills/test/known.py <call>
<frame> <addon> ...` (engine rules, past test logs, memory, earlier tests). A
tested rule may already explain it (category e) with no test at all.

If it can be tested: plan **one run** with the /test skill (its steps 2-4):
widen it to the player's setup (their client, addons, the settings from their
`/cine log`, in and out of combat), probe every open question in the same
run, and build it with the test kit (`Dev/TestKit.lua`,
`ns.TestKit.Define`), which makes the `/cine debug <name>` command, the box,
the undo and the context line. Hand it over through the test queue (/test
skill, "Hand over through the test queue": `Tools/testqueue.py add`, then
`wait <id>` in the background, then end the turn, /test skill); when the wait ends I read it with
`python -I .claude/skills/test/read_log.py testQueue_<id>`.

**USER RULE: we run the tests first.** When it can be tested here, write the
test (new debug code included) and queue it right away, in this same turn.
Never ask "should I write a test?" and never stop to offer it. No findings
report and no player reply until the run's log is read: the report comes from
the test result, not from reading code. (2026-11-29, gamepad Settings close
case: I drafted a reply and asked "Should I write it?"; the user: "WE RUN THE
TESTS FIRST".) A draft reply asking the player for something is only for when
we can't test it here.

**Not reproduced here proves nothing about the player.** Our test only covers
the setup we made. Their other addons, settings, profile, class or a path we
didn't hit can still make it our bug. So never write or imply "something in
your setup must be different", "it works here", or that it's on them or on
the other addon, in the findings or the reply. Say what was tried and that it
didn't happen here *yet*, and keep it open as possibly ours (category f).
Then ask for their setup (step 5).

### 3b. Which version has the fix

Every reply about a fix names the version. Find the fixing commit (read its
diff: it must really fix what the player describes), then:

```
python -I .claude/skills/support/fixed_in.py <commit> --player <their version>
```

- **Player older than the fix**: "this was fixed in v2.1.2, updating should
  sort it out".
- **Player already has it**: it's not that bug: keep looking.
- **Not released yet** (no tag contains it, or the tag isn't on origin yet):
  "fixed in the next update (v2.1.5)". The number is a forecast (latest tag +
  1 on the last number): flag it to the user.
- **Client gates** in the diff: check the fix reaches the player's client.

### 4. Exact commands

```
python -I .claude/skills/support/find_ids.py <words> [--client forever|retail] [--version <theirs>] [--hidden]
```

It builds the settings offline (Tools/offline/ids.lua: the same ids as
`/cine debug ids`, player copy) and prints `/cine find <id>` lines with the
page, label and clients, and with `--version`, whether their release has the
id ("NO" = new since: "in the next update").

- Give **ids only**, never bare label words (labels overlap: "health bar"
  matches five pages). A Show in row is `row:<key>`.
- Check the id's page and label really are the control meant (read the code
  if unsure), and that it's on the player's client.
- A setting with no id of its own: often another control sets it (a slider
  that also turns it off, a grid cell): point to that control. Only a truly
  hidden one gets `/run CinematicDB.<key>=<value>` then `/reload`, the key and
  value type from ns.DEFAULTS.
- Game settings (Key Bindings, game menus) keep their game path.
- Every command under 255 characters, one per line, one paste each.

### 5. Diagnostics to ask for

**Always `/cine log` first** when we don't have it yet (no pasted log in the
case): it's the only way to see their other addons, changed settings and
errors, and any of those could be the cause. Then add the one specific
diagnostic from the table that settles this problem, if it isn't `/cine log`
itself. So a reply asks for at most two commands: `/cine log`, plus one more.
A plain question about a setting we need to test it locally (the other
addon's option, say) can go with them.

| Problem | Ask for |
|---|---|
| Anything, setup unknown | `/cine log` (version, client, changed settings, addons, errors) |
| A frame shows or stays hidden wrongly | `/cine why`, click the frame, Copy report |
| Lua errors | `/cine log` (errors with stacks) |
| Another addon fighting | `/cine conflicts` |
| Lag or low fps | `/cine profiler`, record while it lags, Copy report |
| Client oddities | `/cine selftest` then `/cine log` |
| Game settings changed | `/cine debug cvars` |
| Something specific | the area's `/cine debug <x>` (`/cine debug help` lists them; check it's in the player copy, not dev-only) |

Beyond `/cine log`, ask for the one that settles it, not a list.

### 6. The bug list

`Tools/bugs.md` (the user, 2026-12-12): every player report of a bug is
counted there, whether or not it gets fixed now. Writing it is not a fix: no
OK needed. No player names, it's public with the repo. `python -I
Tools/bugs.py list --all` first, then one of:

- **Not in it**, and it's a bug (c), a clash (d) or can't tell yet (f):
  `add --p <1-4> --bug "..." --client ... --players "1 (<date>, <version>)"
  --know "<the cause, file:line, or: not known>" --next "..."`. Settings (a)
  and game limits (e) aren't bugs: no row.
- **Open in it**: `seen <id> --when "<date>, <version>"`.
- **Under Suspected**: `open <id> --p <1-4>`, then `seen`.
- **Fix shipped**: the player on an older version: nothing to change. On the
  fixed version or newer: it came back, `open <id> --p <1-4> --know "..."`.
- **The player says a fix worked**: `close <id> --why "the player says it's
  fixed"`.

## Report to the user (end of phase 1)

Short, in chat:

1. **Questions first**, if any (cut-off text, missing version or client).
2. **Findings**: category (a-f), the cause with file:line, the fix commit and
   the version it's in, what's checked vs still a guess, what needs an in-game
   test and on which client, and whether we can test it locally (step 4b:
   client and addon installed here or not). Its bug list row (B12, new or
   seen again).
3. **The draft reply**: one plain ```text block, nothing nested, commands on
   their own lines. Also saved as `<short-slug>-reply.md` in the repo root.
   The reply's voice:
   - human first: written like a person talking to a fellow player, a
     warm hello or thanks, "you" and "I", contractions, plain game words
     ("jump into a fight with other players"), no settings jargon or
     how-it-works detail they don't need to act; read it aloud, and if it
     sounds like a changelog, rewrite it
   - short and simple: a few plain sentences, no step lists unless needed
   - say what changed or what to set, and the version it's in
   - not fixed or not found yet: say what we tried and that we couldn't make
     it happen here yet; never suggest it's their setup or their other addon
     (step 4b)
   - no colons in the text; American spelling
   - `/cine find <id>` to take them to the setting
   - end with something like "Hope that helps, please let me know if it doesn't."
4. **Stop.** Offer the next step (the fix, /addon-support, nothing). A local
   test is never an offered step: when step 4b says we can test, it has
   already run before this report.

## Phase 2: on the user's OK

- A fix: first read `.claude/skills/fixbug/two-questions.md` and search where
  else the same mistake is, as more places can mean another fix. Make it
  here with what stops it coming back (luacheck, the offline checks, the
  whats-new skill before any commit), then `python -I Tools/bugs.py fixed
  <id> <commit>` (or `uncommitted`) with its `--searched`, `--where` and
  `--guard`: refused without them. Update the reply to "fixed in the next
  update (vX.Y.Z)". Tell the user **Where else** and **Never again**; the
  player's reply gets neither.
- Other addon support: /addon-support.
- Never post the reply, never close a GitHub issue, never write
  "Fixes #N" in a commit: the user replies to the player first.
