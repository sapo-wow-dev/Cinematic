---
name: test
description: The user typed /test, or a feature or fix needs anything checked in game, or the user says "check log" after a test. Answers "would this work?" from what we already know (engine rules, API docs, past test logs, memory) before any test; when a test is needed, plans ONE wide run that probes every unknown and the questions its own answers will raise; reads the log in full and closes all open questions at once. Aim: probe, build, confirm (three runs or fewer per feature). Keeps a ledger per feature in Tools/tests/.
argument-hint: "[feature or question] | check log [test key]"
---

The user runs several features at once and a test run costs them a /reload, a
trip in game and a reply. **Each run must answer everything it can.** The
failure this skill exists to stop: a log comes back, we find one more thing to
check, hand over another run, and the user ends up testing 100 times.

Target per feature: **run 1 probe (+ first build), run 2 the built feature,
run 3 confirm.** Often fewer: when everything is already known, no probe at
all. More than three means the planning failed. Say so (step 6).

## 0. The ledger

One file per feature: `Tools/tests/<feature>.md` (committed with the feature).
Read it first if it's there: it carries the questions and runs across sessions.

```markdown
# <Feature>: test ledger
Goal: <what the player gets, one line>
Code: <files>

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | UnitPower mana readable out of combat? | forever | NO, secret | rule forever.unitpower.mana-secret |
| Q2 | Curve alpha follows mana in a fight? | forever | open | run 1 step 3 |

## Plan tree (step 3)
Q2 yes -> build the bar on the curve; then need: Q5. Q2 no -> way B (...); then need: Q6. Both probed in run 1.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
```

## 1. Know first (no game)

1. Read the code you'd touch. List every game call, frame, CVar, event and
   state the feature rests on (combat, instance, secret reads, protected
   frames, the client).
2. Look each one up:

   ```
   python -I .claude/skills/test/known.py <call> <frame> <word> ...
   ```

   It searches the engine rules (Tools/engine/rules), the wiki's retail tags,
   each client's /api docs (Tools/engine/api, if dumped), the game's own UI
   code (`source`: each client's BlizzardInterfaceCode export, file:line and
   whether that file loads on the client), every archived and saved test log,
   the memory notes, the per-feature ledgers, the Dev/ test headers, the plans
   and the commit subjects. `--only rules,logs` narrows it.

   **So does every game call a camera plan stands on** (`known.py ResetView SetView CenterCamera`): the Follow Turns Recenter key was
   built on the game's follow swing, which `forever.camera.follow-standing-noop` already said does nothing standing still;
   it cost runs 6 to 12 (2026-12-23, Tools/tests/postmortems/2026-12-24-follow-turns-troubleshooting.md).
   **Every event name a new probe registers goes through known.py too**
   (`known.py MINIMAP_PING`): a probe that registered MINIMAP_PING on a
   frame errored on Forever and wasted a run (2026-12-23, qef49), though the
   rule `forever.minimap.ping-event-closed` already said it.

   **Read the game's code before planning a probe** about how a Blizzard frame,
   template, mixin or slash command behaves (what it calls, which arguments,
   which parts it has, what fills it): `known.py <name> --only source`, then
   open the files it names in the export and read them in full. For a
   template, `python -I .claude/skills/test/gamesource.py --template <Name>`
   says where it's made, whether it loads, its inherits and mixin, and
   whether anything in its chain makes it secure. The code
   answers what it does; a probe is only for what code can't show (engine
   calls, secret values, timing, what's on screen). Only trust a hit marked
   `[loads]` for that client: one export holds every flavor (Forever is game
   type `camelot`), and a `no:` file never runs there. `?:` means the .toc
   doesn't list it (an .xml may include it: check). No export, or "Wow.exe is
   newer", means ask the user to export again: start the game with `-console`,
   at the character screen press `` ` `` and type `exportInterfaceFiles code`
   (once per client). It's Blizzard's code: read it where it is, never copy it
   into the repo.
3. Write each question into the ledger with its answer:
   - **tested** on that client, still current: settled. Don't test it again.
   - **tested NO**: say it can't work, with the proof, and use the rule's
     `works` way round if it has one. No test, unless a patch since may have
     changed it (then it's one probe line, not a whole run).
   - tested only on the other client, `inferred`, `unknown`, or not found:
     **open**. Not being in the rules means unknown, never fine.
4. A past log contradicts a rule, or two rules disagree: fix the rule now
   (date, proof, `status = "changed"` if the game changed), per
   Tools/engine/README.md, and run
   `python -I Tools/offline/run.py Tools/offline/enginerules.lua`.
5. Nothing open: build it, prove it offline (Tools/offline via run.py; a new
   check takes its helpers from `Tools/offline/checkkit.lua`, never its own
   `Check`, `Advance` or `Click`: `checklint.py` refuses a copy), and
   the only run is the confirm run. Tell the user why no probe was needed.

## 2. Widen the net

The user asks about one thing; the run covers its neighbors too. For every
open question, go through this list and add what applies (as probes or steps,
or a line in the ledger saying why it doesn't apply):

- **States**: out of combat, in combat, *after* combat (taint and blocked
  actions often show then), dungeon / raid / city / open world, solo / group,
  mounted, flying, dead.
- **Secret values**: every read the feature makes, in and out of combat
  (Forever makes most fight reads secret). Log type and `issecretvalue`.
  **`type(v) == "number"` is TRUE for a secret number**, so it is not a guard:
  a text's `GetPoint` / `GetBottom`, a plate's size, a unit's health all
  error on the first `a - b` or `math.abs(a)` (q4400, 2026-12-16: a whole run
  lost, and the step's position lines never reached the log). In a test use
  `Steps.Num(v)` (the number or nil), `Steps.Gap(a, b)` (nil if either is
  secret: the verdict then says "unreadable", never errors) and `Steps.Show(v)`
  in log lines. `python -I Tools/offline/stepslint.py` counts the unguarded ones
  (rule `secret-geometry`; the old tests are in its baseline and only go down).
- **A wait is the user's condition, with its numbers** (qfb48, 2026-12-16): the
  user said the two texts happen "at the same time", the wait said "two texts
  up", and a pair 1.3 s apart passed it and proved nothing. Write the prompt's
  condition as the check: `Steps.Together(items, 0.3)` gives the first pair born
  under that apart (or the closest gap), `Steps.TogetherLine(...)` is the log
  line saying which pair and how far apart. A wait whose words say "together /
  at once / same time / same frame" without `Steps.Together` is counted by
  stepslint (rule `together-wait`). A pass that did not meet the user's
  condition is not a pass: check it before queueing, and say what the check
  would have accepted that the user's case would not.
- **Declare the addons, never trust one reading** (q2776 minimapareas,
  2026-12-16: its three addons were off in AddOns.txt, 3 FAILs and 4 steps that
  could not answer; a "settled" wait took one reading, 0 then 0.39 a read
  later). A test that needs addons says `addons = { "X" }` in Define: the kit
  enables an installed-but-off X itself (no character argument, SaveAddOns,
  Reload, off again at the end) and stops with ONE line, "setup not met: X not
  loaded", when X is not installed or still not loaded after the reload
  (`addonsEnable = false`: never turn on, just stop). `testqueue.py add`
  refuses an X not installed (`--no-addons-check "why"` overrides). A test
  with a solo step leaves `addons` out. A value that moves (a fade, a count) is waited with
  `r:WaitStable(fn, holdSecs, timeoutSecs)`, never one read. Pinned by
  Tools/offline/testkit.lua and `testqueue.py selftest`.
- **Data before a cause**: when an offline probe cannot show the number the
  question is about (the harness' screen scale made every height tiny), do not
  change the code on a guess. Log the numbers in one in-game run first.
- **Every state of our own bindings**: a pad or key feature's run presses its
  grab / second stage too, then the game's chords (LB + RB + ...) and view
  buttons. A card left alone proved nothing (2026-12-19, q99b2 then qa0e7).
- **Protection**: InCombatLockdown, protected / forbidden frames, taint, the
  dev error and BLOCKED counts before and after each step.
- **Clients**: Forever first. Retail only when the user brings it up; a
  retail-only change must not change Forever (or the other way round).
- **Cinematic's own state**: CineMode on and off, the page switch and every
  parent switch (style-switch-chain), defaults on a fresh install, /reload,
  migrations. **The kit runs with CineMode off**, so a camera or Vision under
  test sets its Allow outside CineMode ticks (`outsideCineCameras` and its
  own, off by default on new installs), then **checks it is really armed and
  stops if not**: a measurement of the game's own behavior reads like ours
  (runs qd322, qbc91, qde3b, 2026-12-20).
- **How the game fades what you wait for** (q3a2f, 2026-12-23): before a step waits for a frame to fade, read how Frames.lua fades its row. A holder (the party frames' CompactPartyFrame) is never faded, its members are, and a row can also be kept up by a place list (groupShow ticks party and raid frames by default): untick every list, wait on the members. A step that needs a group or a target WAITS for it (r:WaitFor), never skips; `add` refuses a --needs naming a group the test's own needs don't (group_problem).
- **A stand-in for a game frame proves itself first** (qe664, 2026-12-29): 7 checks passed on our own "asked for" state while the
  whole buff row was up by its Show in and the game's display never showed. The verdict asks what is on screen: the stand-in
  shown AND every icon it replaces faded, and the step sets the row's Show in itself (`RowOff`, `JustDisplay` in
  `Dev/BuffEndingTest.lua`). Its first run also takes a shot of the real one before it, to compare by pixels.
- **A "stays up" check needs its control first** (q8e29, 2026-12-25): the frame is seen GONE with the feature idle, or the step aborts, before "it stayed up" counts; without it a reveal, a quest giver near or a place list holds it up and the check passes for nothing. For the minimap, `frameRules[ns.MINIMAP_REVEAL_ROW] = "never"` turns every reveal off, plus `minimapKeepOpen` and `minimapQuestGivers` off (copy `Dev/EuiAddonMenuTest.lua`). And log the mouse's frame through every wait for a fade.
- **Our own button is a special case in other addons' menus** (q87bd, 2026-12-25): MinimapButton.lua's `inDrawer` keeps it on the Addon buttons row, so a test about gathered buttons uses stand-ins for other addons' and hides ours.
- **A new frame row needs its frame on the managed list** (q6ea6, 2026-12-24, Stopwatch and Countdown): a Frames.lua row only fades frames already added by `FRAME_GROUPS` or a scanner (`ns.AddFoundFrame`); its `frames` names are only matched. The offline check asserts the add (`Tools/offline/gametimers.lua`), then the fade steps in game.
- **Never measure places on screen through a real fight** (q7407, q666c, 2026-12-26): mobs hit back, the player turns and
  moves, plates change mob, and no two shots compare. Measure it out of a fight; in the fight only log that the calls are
  taken (errors, blocked). And test where the player SAW it: this report was out of a fight.
- **A timing window comes from a measured timeline, never a guess** (qcf1a, 2026-12-24: three guessed windows, three runs): the first run logs the alpha over time on `GetTime()` (a `r:Shot` in the loop holds it 1 to 2 s), the verdict windows come from that.
- **Which engine a camera runs on** (Follow Turns, 2026-12-23, qf2a5 wasted run 1): the built-in Auto-run and RP Walk
  cameras play AS SCRIPTS (`ns.CameraOffWhy` says "plays run"), so the script's own state is the live one
  (`ns.GetFollowerDebug`), not the orbit's (`ns.GetTurnDebug`, always 0 then), and `IsCameraOffHere` true is not "off".
  Before writing a camera test, read which path the camera uses and replay it in `Tools/camera-sim` first (it runs the
  real Camera.lua: `sim.lua forever <name>`); a test that reads the wrong engine fails by itself.
- **Other addons** that touch the same frames (Support/), the gamepad.
- **What the user sees**: screenshots of each change, paced.
- **Cost**: ms per frame if it runs in OnUpdate or on every plate.

## 3. Think past the run (the step that saves runs)

Before writing the test, for each open question write its possible answers
(yes / no / secret / errors / nil / something else) and, for each answer:
what you'd build next, and **what you'd then need to know**. Any game fact in
that second list goes into *this* run too. Write the tree in the ledger.

- Two ways might work: build both, test both in the same run (A/B), log
  which won. Don't test way A, learn it fails, then come back for way B.
- The code is cheap to write: run 1 carries the first build behind the probes,
  so run 2 is the finished feature, not a second probe.
- Several features in this session wait on the same game state (one fight,
  one dungeon): one run covers them all.
- Ask: "the log is back and every probe answered. Can I finish the feature
  from it with no further facts?" If no, the run is missing something. Add it.
- Another addon's bug report: read both sides' code to the end first, and
  write down WHEN each side acts (our list built at the first fade; theirs
  set at their first update). The test sets things up in the order a player
  gets them, not the order the setup call makes easy: the grey box took 5
  runs that detached first, the one order that hides the hole, where 20
  minutes of reading found it (2026-12-11, Tools/tests/postmortems/
  2026-12-11-betterblizzplates-addon-support.md).
- A stand-in does what we think the game does, so a fix that rests on WHEN
  the game does something (a line up as it's written, a frame placed at once)
  passes there whatever the game does. Find that timing in the rules or a past
  log; not there: the first run watches every frame for it and the build looks
  until it happens (2026-12-11, Tools/tests/postmortems/
  2026-12-11-support-hide-the-game-s-quest-progress-line.md: two runs).
- Judge what shows by a shot at a known spot (log the frame's rect first, a
  shot with it up), never by "the last SetAlpha a hook saw": hooks put on at
  different times record nested writes out of order (q874c read "last 1"
  for a part ours had already set to 0 inside that very call).

## 4. Build the run

Build every new test with **the test kit** (`Dev/TestKit.lua`, dev copy; the
example to copy is `Dev/KitCheckTest.lua`). One `ns.TestKit.Define({...})` in
`Dev/<Name>Test.lua` (add it to CinematicDev.toc) gives `/cine debug <name>`
with all the in-game-testing rules already kept, so the test only says its
steps:

- the command itself: `/cine debug <name> [full | step numbers | restore]`,
  typed again to stop; `/cine debug kit` lists every kit test. No Slash.lua edit.
- **focused runs** (the user, 2026-11-22: "once we know something works ...
  test just what we need", reload boxes and questions cost the most time):
  see "Prove once, then leave it out" below.
- the big lasting box per step, no hidden time limit, a DONE box;
- CineMode off for the run, kept off, back after (`cineMode = true` only for
  a test about CineMode);
- `settings = {...}` and `r:Set(key, v)`: the undo saved in
  `CinematicDB.<key>Undo` before the first change, put back at the end, on a
  stop, or at the next login after a /reload mid-run. Anything else to put
  back: `r:Keep(k, v)` + `putBack = function(extra) ... end`;
- the log: a **context line** (version, client, build, zone, instance,
  combat, group, level, class, UI scale, loaded addons, the def's `settings`
  and `cvars`, its own `context`), a **state line** and the dev error /
  BLOCKED counts per step (a blocked action fails the step by itself), the
  verdicts and a summary at the end. The run before stays in `<key>PrevLog`.

Inside a step (each `run = function(r)`, in a coroutine):

| Call | What it does |
|------|--------------|
| `r:Probe(label, fn, ...)` | one fact: `probe <label>: ok= type= secret= value= err= [more=] [rule=]`; label `{ label=, rule="<engine rule id>" }` ties it to a rule |
| `r:Fields(label, { name = fn, ... })` | several reads of one thing in one line, each on its own |
| `r:Verdict(ok, text)`, `r:Pass`, `r:Fail`, `r:Skip(why)` | PASS / FAIL / SKIP lines; make them unable to pass by accident |
| `r:Set(key, v)`, `r:Keep(k, v)` | change a setting / keep own state, undo first |
| `r:WaitFor(text, { events = {...}, filter = fn } or { check = fn })` | asks the user (box, YOUR TURN), waits for ONE event or a check, no time limit; returns what woke it. `handsOff = true` when the user does nothing (a wait on the game): HANDS OFF, no sound, not counted as an ask |
| `r:Prompt(text, sub, seconds, buttons, handsOff)` | the box without waiting |
| `r:Click(text, fn, label)` | a call the game takes only from your click (SendChatMessage...): a button, `fn(r)` runs **in the click**, returns `ok, ...`. Made straight from a step it runs in a timer's `resume()` and is blocked ("blocked: resume()"; the kit then says so) |
| `buttons = {...}` (WaitFor opts, Prompt, a step's `buttons`) | **buttons, never "type /cine ..."**: answers (`"Yes"`: the wait returns `"button", "Yes"`), `{ label, fn }`, `{ kind = "editmode" }` (opens Edit Mode by a secure click, no taint), `{ kind = "reload" }` (secure /reload; the run picks up at the next step after it). Skip step and Stop are on every step by themselves. A step that needs the player to change a game setting gives the button that opens it. Old tests: `ns.TestKit.ShowButtons(entries)` / `HideButtons()` |
| `r:Sleep(s)`, `r:Shot(label, { behind = frame or {frames} })` | wait; a paced screenshot (1.5 s settle with the box up, the box hidden only 0.1 s before and 0.1 s after the call, calls at least 1.05 s apart: a file is named by the second; q4dec 2026-12-18); `behind` puts a solid background behind the frame(s) the shot is about, for that shot only (`pad`, `color` optional). **Give every shot of a frame or text a `behind`**: it reads far better than against the world |
| `r:Overlaps(control, page, { its label })` | what a placed control covers on its page: every visible button, tab, box, slider and line of text it overlaps (empty: clear). **Every control you place or move on a settings page gets it**, in game (offline stand-ins have no layout) |
| `r:Proven(what)` | true (logged "proven, not checked again") unless the run is `full`: `if not r:Proven("seen in run 3") then <check or question> end` |
| `r:Log(text)` | anything else worth having |
| `Steps.Num(v)`, `Steps.Gap(a, b)`, `Steps.Show(v)`, `Steps.Together(items, seconds)` + `Steps.TogetherLine(...)` | **secret-safe reads and the user's "at once" as numbers** (section 3, Secret values): never `type(v) == "number"` as a guard, never a looser stand-in for the condition a wait's words state. Checked in `Tools/offline/teststeps.lua`, counted by `stepslint.py` (`--selftest` runs the rules on q4400's and qfb48's own code) |
| `Steps.Cine(r, on)`, `Steps.Need(r, "crowd" \| "outOfFight" \| "fight" \| "enemyTarget", opts)`, `Steps.WatchParts(...)`, `Steps.FriendRows(r, plate, name)` | **the library, `ns.TestSteps` (Dev/TestSteps.lua): take these, never write your own `Cine`, `Crowd` or "Leave the fight" wait.** A Need shows what it sees under the box once a second, logs it every 10 s, and has "Can't do it" at once (returns false: skip the step). A world wait on something the world must do (a player with a target) uses `Steps.Need`, found by the part shown, and a plate's unit is `Steps.UnitOf(plate)` (`namePlateUnitToken` is nil on Forever's plates). New piece: add it to the library with a check in `Tools/offline/teststeps.lua` and a step in `/cine debug kitparts`. `python -I Tools/offline/stepslint.py` fails a test that makes its own copy (the old ones are in its baseline and only go down) |

Never call `Sleep` / `Shot` / `WaitFor` inside a pcall (Lua 5.1 can't yield
across it).

### A menu change: every state the page can be in

A control placed or moved on a settings page is checked in game, by the
test, in **every state that page can be in**, not just the one the change is
about: its part loaded and left out, its switch on and off, tabbed (header
dropped, ns.DropPageHeader) and not, each client. For each: open the page
(`ns.OpenOptions`), `r:Overlaps` on the control, inside the page's width, no
off card over it (`ns.PageOffCardWanted`), a shot behind `SettingsPanel`.
(2026-11-22: Load Style sat on the Themes tab with Style loaded; the tests
only ever opened the page with Style left out. The user: "checking the menu
should be a common step in development".)

**A theme test sets each page's reach** (qb4ef, 2026-12-26): a page with the user's own look keeps the theme off it, so set
`styleThemeReach<Page>` for the run and stop if the look on the frame isn't the theme's (copy `Dev/ThemeArtTest.lua` step 8).

**The page must be seen, not only shown** (qbbaf, 2026-12-25): the game's own option was off, its "Turn on" card covered
the page in all 8 shots, and 17 checks passed. `IsVisible` stays true under an off card (it only fades the page) and
`ns.PageOffCardWanted` doesn't count the game's option: check `GetEffectiveAlpha` over 0.9, and set the option for the run
(`ns.GAME_OPTION_PAGES`; copy `KeepYours` and `Open` of `Dev/PersonalStylePageTest.lua`). **`--class` holds every step of the
run** (q9fd3): queue the steps any class can run without it, the class's own step apart.

**A new or changed setting on a page is changed by clicking its own control**,
in the test (`box:Click()`) and offline by redrawing before the look's own
refresh, never only by `r:Set` + a refresh call: the control redraws the page
first. (2026-12-21: ticking Roll Vision's Classic box threw, after three
runs that set the value in code had passed; Dev/RollLookTest.lua "switch".)

### Prove once, then leave it out

Every user action (a Reload click, a "do you see it?" question, a shot to look
at) is paid once. After the log proves it:

- mark it **proven** in the test, with what proved it:
  - a whole step: `proven = "<test> run N: what it showed"` on the step: left
    out of normal runs, the start line names it;
  - one check or question inside a step: `if not r:Proven("...") then ... end`;
  - a test over many parts or rows (loadparts' `PARTS`): `proven` per entry,
    the run takes only the unproven ones, so a new part is tested alone.
- A step or check can be proven only by a PASS in a real log. A FAIL, a SKIP,
  or a check whose code changed since loses its mark: unmark it on the change.
- A normal `/cine debug <name>` then runs only what's new: hand that over while
  working. The ledger says what is proven and by which run.
- **One full run at the end**, before the commit (or release) the work goes in:
  `/cine debug <name> full` runs every step and check, proven or not. Say in
  the hand-over that it's the full one.
- Grow a test by adding the new checks as unproven, never by making the user
  sit through the old ones again.

**Old tests** (written before the kit) are wrapped by `Dev/TestKitWrap.lua`:
their steps stay as tested, but each run gets the kit's context lines, the run
before kept in `<x>PrevLog`, and a closing errors / blocked line at /reload;
tests that write into the main log (`ns.Log("<category>", ...)`) are copied
whole into `CinematicDB.<cmd>KitLog` (read_log.py `<cmd>KitLog`). When an old
test needs real work, rewrite it onto the kit and take its line out of the
`OLD` list. Renaming an old test's start function: change its line too
(`/cine debug kitcheck` step 7 and `Tools/offline/testkitwrap.lua` catch a
missing one).

Before handing it over: luacheck, then the **offline tryout**:
`python -I Tools/rehearse.py <test> [steps]` (3 to 10 s) plays the real test
through the real kit, with the player's saved settings and a pretend clock.
`testqueue.py add` runs it by itself and **refuses the run on an offline FAIL
or Lua error**: fix the test or the code. Only when the game alone can show
it: `gameOnly = "why"` on the step (for good), or `--game-only "<step>: why"`
on the add (this run). **Try the step without `gameOnly` first**, and put what
needs the world (a crowd, a fight) in its own last step: marked out of habit,
it cost two runs (qf0d9, q51d1, 2026-12-28), and the step then played 14
checks offline. A check let through that then passes in the game is
learned and not asked about again (`rehearse.py --limits`). It can't see
secret values, protected calls, real text or the camera, and another addon's
test isn't tried. `--no-tryout "why"` is for a broken stand-in only.

**Say what must be on**: `on = { "shoulderCam", "cine", { cvar = "...", is =
"1" }, { module = "style" } }` in the Define (off: the run stops) or on a step
(off: the step ends). The kit looks right before the first verdict, after the
step's own setup, and one line says what is off. Every new step whose feature
has a switch or is held to CineMode gets one: without it, a test whose
CineMode never came on can pass offline and in the game. A FAIL also logs
"off as it failed: ..." with the test's settings that were off.

`add` also prints up to three **known game rules** about the calls the steps
make (Tools/knownrules.py). Read them before the user runs it: a rule that
says the call fails means the step is wrong.

**A fail in that rehearsal is never "only offline", also when HEAD has it**
(q5c53, 2026-12-26: five waved off, all five the test's own, stale after a
page changed): find its cause, and get it to 0 fail before queueing. A step
that needs a setting sets it itself: the step before may have left it off.
Count the user's actions: everything proven costs none (leave it out). Then
hand it over through the **test queue** (below). Log the run in the ledger.

### Hand over through the test queue

Several sessions work at once; each queues its kit test instead of handing the
user a command, and the user runs them all from one click
(`Dev/TestQueue.lua`, `Tools/testqueue.py`):

```
python -I Tools/testqueue.py add <test> [steps | full] --wait --session "<this session's sidebar title>" --note "<what it checks>" --answers "<the open questions this run closes>" [--why <reason> --changed "<what changed since the last run>"] [--ledger Tools/tests/<feature>.md] [--needs "<where to be / what to have>"]
```

**Always run the add with `--wait` AND `run_in_background`: ONE call that
queues and waits (USER RULE 2026-12-17: run qb074 was queued, no wait was ever
started, and the result sat unread until the user said so).** The session is
woken when the saved result lands; read it and report at once. A separate
`wait <id> --timeout 600` (background) is only for a run already queued without
`--wait`. The game saves the log on the user's /reload, so tell them that.

**The justification (USER RULE, 2026-12-10: "i often find myself running
tests 10-20 times easily").** Every add says why the run is worth the user's
time, and it all goes into `Tools/tests/history.jsonl` (Tools/testhistory.py,
git-ignored) so the next session and /test-retro can see why runs happened:

- `--answers`: every run, the open questions this run closes (the ledger's
  Q numbers and words). Can't name one? Don't queue.
- From the session's run 2 on, `--why` (why the last run couldn't settle it)
  and `--changed` (the fix, the test change, the setup since). `--why` is one
  of: `next-build` (the code moved on, expected), `test-bug` (the last run was
  the test's fault), `setup` (its setup didn't hold), `missed-state` (it left
  out something knowable before), `new-question` (the log raised it),
  `user-redo` (Requeue), `confirm` (the full run before the commit). Be
  honest: `test-bug` and `setup` mark the run before as **wasted**, and that
  is what the retro learns from.
- `add` warns when not a byte of the addon's code changed since the session's
  last run: it will show the same thing unless the game's state changed.
- **Reevaluation at run 4, 7, 10...** (not a stop: a re-plan). `add` prints
  the runs so far with their whys and refuses until the ledger (`--ledger`,
  kept for later runs) has, filled in:

  ```
  ## Reevaluation before run 4
  - Broke: <which assumption broke the plan>
  - Unknown: <EVERYTHING still unknown, not just the next thing>
  - Covers: <which step answers which; what it can't, and why>
  ```

  Then widen the run (step 2 and 3) to cover all of "Unknown" and add again.
  A Requeue (`--why user-redo`, the button's command) needs none.

**`--session` is this session's sidebar title, word for word (USER RULE,
2026-12-03).** Not a handle you make up, not the `name` the app gave a linked
session: the in-game box shows it, and the user finds the session by it
("the session names dont match to what the test shows": the box said
"rest-loops" for "Put Cinematic's polling loops to sleep at rest"). Look the
title up with the session tools (`get_session` / `list_sessions`, this
session's row) before the first `add`; use the same text for `errors
--session`. The script refuses a name with no spaces.

**Wait in the background, then END the turn (USER RULE, 2026-12-01).** A
session waiting for the user to run a test is Ready, not Working: start
`wait` with `run_in_background`, write the hand-over, and end the turn. The
turn's end shows the session as ready and pops the Windows notification
(`.claude/hooks/ready_toast.py`). When the result is saved, `wait` exits and
wakes the session: read the log, then end the turn with the findings. Exit 2
(10 h, nothing ran) leaves the entry queued: start one more background
`wait`. No sidebar group moves.

- The game shows a picker: queued tests first, then every kit test, each with
  Hands off / Needs you and what it asks. **Per step** (Tools/testscan.py,
  2026-11-25): each step is read with the helper functions it calls, and only
  the steps this run takes count (`cdmgrid 1 2` is hands off though step 13
  asks), with which steps ask ("(steps 3, 5)"). `python -I Tools/testscan.py
  <test>` prints a test's steps. A wait with words is YOUR TURN unless it says
  so: **every wait or prompt the user does nothing for gets `handsOff = true`**
  (`r:WaitFor("Waiting for X to load", { handsOff = true, check = ... })`, a
  step's `say` with `handsOff = true`, or words saying "hands off"); a Reload
  box counts as a Reload click, not an ask. A wait with no words that still
  needs the user (a fight, a place) can't be seen: give the test
  `needs = "..."` in its Define, or `--needs` here. The user checks groups
  (Hands off, Needs me) and runs them.
- Buttons you're asked to click (Reload, Open Edit Mode, Target yourself, a
  prompt's answers, r:Click's) are big under the box with a pulsing orange
  glow, and the box says "Your turn: click Reload below."; Skip step / Stop /
  Stop queue / Requeue / Report issue stay small up top. A plain
  `Kit.ShowButtons` entry goes big with `big = true`.
- While it runs: every box opens with **YOUR TURN** (orange edge, a sound,
  again every 45 s up to 3 times while it waits) or **HANDS OFF** (blue, no
  sound), and the queue's panel at the right shows every test (WAITING /
  RUNNING step n/m / PASSED / FAILED / STOPPED / SKIPPED / AGAIN), its counts
  and errors, and each error with the test and step it came in; at the end
  it's the summary. The panel and the red error window are out of every
  r:Shot. An older test's own big prompt (ns.TestPrompt) goes on the kit's
  box, not a second box.
- Errors per step: each step's errors get a `step 3 probe error:` line, the
  run's `during the test:` lines end `| first in step 3 probe`, and every
  saved deverror line says `[in <test> step 3/7 probe]` (or `after <test>'s
  DONE`, `test queue, between tests`).
- **Report issue**: the user can flag a test while it runs (the button on
  every step's row, and on the older-test strip): the test, its step, what
  it asked, and their message. `wait` prints each as `ISSUE the user
  reported (client, step): ...` and exits 1 even on a clean result; the
  test's log has an `ISSUE reported by you at step ...` line where it
  happened. Treat it as a FAIL of that step: answer it before anything else.
- Which client: `--client forever | retail | both` (default: either, the
  first client that runs it). Each client's picker runs only its own and
  lists the rest under "Waiting for ..."; `wait` holds until every client
  asked for has saved a result. `testqueue.py list --client retail` is what
  retail still owes. **Queue `--client forever` (USER RULE, 2026-12-26: "we
  shouldn't need to test each client every time")**; retail only when the
  user asks or the change is retail's own.
- Kit tests and older tests (Dev/TestKitWrap.lua's OLD list) can both be
  queued. An older test never says when it's done: the game runs its
  command and the user clicks Done on a strip at the top when its box says
  it's finished; its result is RAN with its PASS / FAIL lines counted, its
  log copied to testQueue_<id>Log like the rest. Give an older test
  `--needs` (the picker can't scan it).
- The reply is then: queued as `<id>`, "/reload, then click Run all" (the box
  offers every session's tests; it also says the box will ask for, if
  anything), and that the results come back on their own after the Reload
  button at the end. No "check log" needed: the background `wait` wakes the
  session when the result is in. Several tests from one session: one
  background `wait` per id.
- When `wait` ends: `read_log.py testQueue_<id>` (it prints the command) is the
  check log for this run, the test's log copied apart under its id, so another
  session running the same test can't take it. `wait` takes the entry off the
  queue; a code change after queuing needs a new `add`.
- **Requeue button (USER RULE, 2026-11-23: "sometimes i just mess it up").**
  Any result that isn't clean (a FAIL, STOPPED, CUT-OFF, DID-NOT-START or a
  reported issue): `wait` prints `requeue: <add command>`. The turn's
  `wrap_up` ALWAYS offers a **Requeue** reply button (first, unless a fix is
  clearly needed first: then "Fix + requeue" first, "Requeue" second). On the
  click, run that exact add command (and a background `wait` on the new id, then end the turn);
  never requeue on your own.
- `list` shows every queued test and result; `remove <id>` or
  `--session "<name>"` takes them off; `/cine debug testqueue` brings the
  offer back in game, `testqueue clear` drops what's waiting.
- Dev/TestQueue.lua and Dev/TestQueueList.lua are in CinematicDev.toc: the
  first time after that line was added, the game needs a restart, not a
  /reload.

## 5. Check log

```
python -I .claude/skills/test/read_log.py <key> [client]
```

**Inspect every error (USER RULE, 2026-11-25).** The kit ends each run with
`errors during the test: N kind(s)` and one line per error that grew: kind,
count, first Cinematic file:line, and `THIS TEST'S FEATURE` or `another
feature` (give the test `files = { "UI/X.lua", ... }` so it can tell). What
fires after DONE until the /reload (in the queue: until the next test
starts) comes as `errors after the test:` lines, in the queue's copy too; a
test's own Reload button inspects what came before it. List every one in the
reply with its owner, and get each fixed: here, or sent to the session that
owns it. Never "not this feature" and move on. The red error window stays
shut while a run (or the whole queue) goes, so it never covers a shot; it
opens at the end if errors came (ns.DevErrorWindowHeld / Release).

Both `read_log.py <key>` and the queue's `wait` print an `== errors:` block
(errorlog.py): the kit's tally, each inspected error once with its count,
place and owner, the saved deverror / BLOCKED / ERROR lines since the test
started that the kit's lines don't cover (an older test, a mid-run reload),
and each matched to Tools/errors/known.lua (KNOWN accepted / REGRESSION /
open, or NEW: /error's root-first rules). `wait` exits 1 on any error (an
`ERRORS:` line) but prints no requeue for errors alone: the run was good, the
errors get fixed.

**Auto fix (USER RULE, 2026-11-25: "i need the test kit to auto fix
errors").** `wait` also prints `== queue errors`: every saved error of the
whole queue run, load errors at its reloads and between tests too (those
belonged to no test, so no session fixed them and they came back every
reload). Each one not accepted in known.lua is claimed for ONE session
(Dev/TestQueueErrorClaims.json, the first whose `wait` sees it). `FIX NOW
(yours)` = fix it now at its root, /error's rules and a known.lua entry,
without asking, whoever's feature or file it is; commit only your own lines
(a file nobody committed yet: leave it in place and say so). `claimed by X` =
X fixes it. `python -I Tools/testqueue.py errors --session "<name>"` runs the
same sweep by hand.

Prints the test's log, the errors block, the session's chat / blocked lines,
the screenshots taken since it started (open every one), the game's own logs
(the console's errors and warnings from the last UI session, saved even
without `-console`, and Logs/FrameXML.log's load errors since the test
started: errors in Blizzard's code and syntax errors show up there, never in
our log; `(game code only)` marks a stack with no Cinematic file, which may
still be ours through taint or a frame we made), and archives the log
in Tools/tests/logs/ (git-ignored) so known.py finds it later. With no key it
lists and archives every saved test log. The game writes the file on /reload
or logout only: an old "saved" time means ask for a /reload, don't guess.

Then, in this order:

1. **Rules**: every engine fact the run showed goes into Tools/engine/rules
   (new or updated, date, proof). Run the enginerules check.
2. **Ledger**: answer each question; follow the plan tree to the branch the
   answers picked.
3. **The test itself** (it gets better each log): wrong verdicts and why, values
   you had to guess, what the user would have seen that the test didn't check.
   Fix all three. Then mark what this log proved as `proven` (step, check or
   part), so the next run doesn't ask for it again.
4. **Decide**:
   - everything answered: build or finish; the next run is the confirm run.
   - still open: write in the ledger *why this run couldn't answer it* (a
     state never reached, a probe missing, the test's fault). Fix that cause,
     then redo step 3 for **all** open questions together. One run for all.
   - **Never hand over a run that adds one more check** while other things
     that will need checking are known. Find them now.

## 6. The budget

The queue counts the session's runs (`testqueue.py report --session "<title>"`
lists them with their whys and which were wasted).

- Run 4, 7, 10: the reevaluation above, written in the ledger before `add`
  takes it. Tell the user plainly ("this is run 4 because X; it now also
  checks Y and Z"). Sometimes a fourth run is the right call; it is never a
  surprise.
- `wait` prints `WASTED?` for a run that didn't really run (every step
  skipped, stopped, cut off): find why before the next run and say it in its
  `--why` (`setup` or `test-bug`), then make the test or the queue catch it
  next time (a preflight, a setup step, an `add` check).
- A run wasted by the test (a false FAIL, a step that couldn't happen) counts
  too: that's what step 3 of check log is for.
- A step that needs the Shoulder Cam over your shoulder (a slide, an offset): copy the setup of
  `Dev/RangeHintTest.lua`'s follow step, never write it from memory: `shoulderCamAlways`, lift the
  `shoulder:cam` rule in `frameRules`, `shoulderCamNoticed`, `outsideCineCameras`, then wait until
  `ns.ShoulderYouShift()` is over 5. Its 5 s demo and Always alone both read 0 (runs 52-54, craftcast spot).
- A look or tint tuned from a mock's CSS strengths: the game's texture reads a fraction of it, so the
  first game run is a calibration. Shoot two or three strengths in that one run, not one per round
  (runs 44-50, the screen edges: five runs for one tint).

## 7. Done

The ledger ends with every question answered and the runs used.

**Post-mortem past the budget (USER RULE, 2026-12-10).** A session that
used more than 3 runs writes one when its work is done (`wait` reminds it):

```
python -I Tools/testqueue.py postmortem --session "<this session's sidebar title>"
```

It writes `Tools/tests/postmortems/<date>-<session>.md` with the runs filled
in from the history; fill in what went wrong, what would have caught it
before the run, the cause, and **the changes made because of it** (kit code,
a queue check, a preflight, a skill line or an engine rule, with file:line).
A lesson with no change behind it doesn't count: make the change now, in
this session, or say what it would need. Commit it with the work.
/test-retro reads them all. The engine
rules hold every game fact. A memory note only for a lesson about how to work,
not for game facts (those live in the rules). Don't commit unless asked.
