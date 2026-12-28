---
name: addon-support
description: The user typed /addon-support, or asked to add or extend Cinematic's support for another WoW addon (a player says "doesn't work with X"). Checks the installed copy is the latest release, learns how the addon works (how a player starts and sets it up, what turns each of its parts on, the calls a test can make) so the user never has to, scans its code (every client's copy) for its frames, the game frames it replaces, fade/hover traps, feature clashes and taint risks, reports a plan with a test per frame, on the user's OK writes the Support file and the addon's ready recipe (tests set the addon up themselves, or show the exact clicks), then proves it in game (addon alone with Cinematic, set up, every row hidden and shown, every frame on screen covered).
argument-hint: "<AddonFolderName> [what the player reported]"
---

Adding or fixing support for another addon. Two phases: **report**, then **build only after the user says OK**. Then an in-game test that proves every frame.

## Phase 0: Support Lab first (dev, 2026-12-23)

Support Lab (Tools/addon-support-2-plan.md) learns an addon by several clues at once, so start there and spend your reading only on what it leaves:

1. `python -I Tools/supportlab/export.py` (refreshes Dev/SupportLabCode.lua from the installed addons), then in game Options > Addons > Support Lab (Add support): the page shows Sure / Ask / Leave per frame; answer the Asks; Add support saves the draft.
2. `python -I Tools/supportlab/write.py <Addon>` writes `Support/<Addon>.lua` and both TOC lines from the saved draft (after a /reload).
3. Phase 1 below then covers only what the draft marks "NEEDS A PERSON" (traps, clashes, taint) and what the scan finds that Support Lab can't (section 3b, 5, 6).
4. Test the tool itself, never trust it blind: `python -I Tools/supportlab/backtest.py` (offline score against our hand support; FAILs on a drop) and the queued `supportlab` test (`gaps.py` judges its log). A frame it got wrong that reached a player: add the gap as a case and fix the clue.

## Phase 1: report

1. **Latest version first.** Support written against an old copy misses what the new one adds, and the in-game test runs on the installed copy, so it has to be the latest:

   ```
   python -I .claude/skills/addon-support/latest_version.py <AddonName>
   ```

   It reads each client's installed version and asks GitHub for the newest release (the toc's links, `KNOWN_REPOS` in the script, or `--github owner/repo`). Exit 0 = up to date. Exit 3 (BEHIND) = **stop and ask the user to update it** with their addon manager, in every client it shows, then run again. Exit 4 (can't tell) = look up the latest version yourself on the pages it prints (Wago, CurseForge, its GitHub: web-fetch or search), and when you find its GitHub repo, add it to `KNOWN_REPOS`. Exit 2 = not installed: ask the user to install it. Never download the addon yourself; the user's addon manager does that.

2. Run, from the repo root, with the addon's folder name (as in Interface/AddOns):

   ```
   python -I .claude/skills/addon-support/scan_addon.py <AddonName>
   ```

   Add `--all` for every hit in a list, `--libs` to include embedded libraries. Section 2 reads every client's copy (a frame only one version makes is marked `only _retail_`), with nested XML names (`$parent`) and template children resolved. The scan is static: frames built at runtime from data, unnamed frames and ones its code makes later still slip through. The in-game test (Phase 3) is the final word on frames.

3. **Learn how it works, so the user doesn't have to.** The user doesn't know these addons and has no time to learn them (2026-11-25: "even just getting the addon to work or set it up for a test can take me hours to understand"). That's your job, done once and written down. Start from `Tools/addon-kit/addons/<Addon>.md` if it exists (check it against this version: anything changed, fix it), then the scan's section 1b, and read the code it points at: its slash command handler, its defaults table, its first-run / installer code, its options (what each visibility switch does), and the functions that show its windows or load its content. Find out, with file:line for each:
   - **what it is for** and what a player sees once it works, part by part (one line each);
   - **how a player starts it**: an installer or welcome wizard on first login (and the saved flag that says it's done), a profile to pick, a slash command, a minimap button;
   - **what each frame needs before it shows**: content to load (a guide, a quest, a profile), an option that's off by default, a state (a target, a group, a dungeon, a vehicle, combat, a pet, a battleground);
   - **how a test can get each of those itself**: a global call (`Guidelime.toggleMainFrame`, `SlashCmdList.X(...)`), a value in its saved table (r:Keep the old one; some need a reload to take), or nothing: then the exact clicks, with the button and window names as they read on screen. Calls inside its private addon table aren't reachable: say so rather than guess.
   - **what it does by itself** that can surprise a test: it hides a part when another closes (Guidelime's arrow with its guide), it fades on its own, it resets on reload.

   Write it to `Tools/addon-kit/addons/<Addon>.md` (format: that folder's README), tested facts marked with the run that proved them. It feeds the ready recipe (Phase 2 step 2) and the next /addon-support for this addon.

4. The scan only points at places. Read the addon's code itself (the files and lines it names) before deciding anything. Read the scan carefully, then:
   - **Section 2, frames**: **every** named frame gets a decision, none skipped: each UNHANDLED one is either on screen during play (bars, unit frames, trackers, meters, buttons, popouts: it needs a row or a fade) or a window, settings panel, preview or invisible helper (left alone). Open its file and check: being in a list doesn't make it handled (DaylightUI's buff popout and private debuffs were listed and still missed). Work out the patterns behind built names (`"X" .. i`, `*` where the scan can't read a part) and when each frame gets created (load, first use, combat end). Unnamed frames count too: find the ones that draw on screen (a backing frame, a `.back` field) and reach them by their named owner. Frames whose names don't start with the addon's (Questie's `TrackedQuests`) are listed from a plain search: check them too, and if the addon uses a short prefix of its own, add it to `EXTRA_PREFIXES` in Tools/addon-check.py.
   - **Section 3, game frames**: what it replaces or hides. A replaced frame means its frame should fade with that game frame's row (`ns.FadeWithRows`). **Only the frame that really stands in for the game's goes on that row**: its extras the game frame never had (a waypoint arrow, level splits, a timer, a popout of its own) are frames of their own and get their own `ns.ADDON_FRAMES` row. Test each one: would a player want it up while the game frame it'd follow is faded? If so, it's its own row. (Missed for RestedXP: its arrow rode on the Quest tracker row, so players couldn't keep it up while the guide faded.) A frame it only reskins means following its alpha (`ns.FollowOwnAlpha`) or leaving it alone (`ns.LeaveAlone`). Rows live in `ns.COMBAT_SHOW` (Frames.lua); look up row keys and groups there and copy how the existing Support files map them.
   - **Section 3b, our features on those frames** (the addon kit's touch points): for each game frame it replaces, hides or restyles that Cinematic also touches, our files and the settings that reach it. **Every listed feature gets a decision**: still fine, stands aside for the addon (`ns.AddFeatureYield` / a Conflicts row), or a fix. This is the check the old flow lacked: Show just those messages drew lines twice under DaylightUI's chat (2979131) because nobody asked which of our features sit on ChatFrame1. What's meant to differ with the addon loaded is declared with `ns.AddonKitExpect(addon, probe, field, note)`, which takes wildcards (`"frame.*"`, `"*.alpha"`).
   - **Section 4, traps** are what break our fades and hovers. Read every SetAlpha hook in full: one that turns the mouse off below some alpha means the frame needs `ns.HOVER_BY_RECT`. One that sets alpha back means it fights us: `hookAlpha`/own+hook, or `ns.NO_SECRET_ALPHA` if it does math on the value. Its own visibility settings (mouseover, combat fades) mean it sets alpha itself: follow it rather than fight it. A 1x1 holder hovers by its children (already handled). SetIgnoreParentAlpha parts won't fade with their parent.
   - **Section 4, 3D models**: **every one listed gets a decision**, in the report too (missed four times: EllesmereUI, Spoken, Forever 3D Portraits, Farmer's Grind to 60 window). A model doesn't take its frame's alpha, so its face stays up alone round a hidden frame. For each, say which it is: (a) in a window, tooltip or options preview we never fade: nothing; (b) in a frame we fade, up to 4 deep: `FadeDetached.lua` takes it by itself, nothing to write, but it needs a screenshot with the frame hidden; a ModelScene goes with its frame by itself (rule forever.modelscene.follows-parent-alpha; Retail not tried); (c) the addon writes the model's alpha itself: `ns.AddModelFade` in its Support file ("own", "frame" or a function); (d) in a unit frame whose alpha can be secret: `ns.FollowModelAlpha`. A test that reads only the window's alpha proves nothing about its model: use `ns.ModelsLeftUp(frame)`. (`ns.AddPortraitFrame` is something else: it keeps a player frame up while health recovers.)
   - **Section 5, clashes**: CVars it sets that Cinematic also sets (camera, nameplates, minimap rotation...), and features of its own that do what one of ours does (AFK screen, quest dialogs, tooltip/minimap/chat look, damage meter). Each one is a candidate Addon Conflicts row (`ns.AddConflict` / `ns.AddFeatureYield`).
   - **Section 6, taint**: hooks on game code we also touch, secure frames we'd fade (SetAlpha is fine, Hide/SetParent in combat is not), state drivers that show and hide frames themselves.

5. Read Cinematic's side. Start with the existing `Support/<Addon>.lua` if the scan says there is one: extend it, don't start over. Pick the closest model file: FlareUI / ElvUI / EllesmereUI (whole-UI suites), Bartender4 (bars), Plater (nameplates), Questie (quest tracker and minimap pins), Details (meters), Glass (chat), DialogueUI / Immersion (quest dialogs), LeatrixPlus (assorted tweaks). The helpers are in AddonSupport.lua and Frames.lua:
   - `ns.ADDON_FRAMES` rows (Addons page): key, addon, label, short, about, note, names, patterns, match, hookAlpha. Rule: **one of its frames = one row**, never several frames sharing a row. The rule covers `ns.FadeWithRow(s)` lists too: a name list there is several frames sharing a HUD row, fine only when each one stands in for that game frame (section 3). When extending an existing Support file, check its old `FadeWithRow(s)` lists against this too: files from before 2026-11-12 grouped frames freely, and the 2026-11-12 split only went through `ns.ADDON_FRAMES`.
   - `ns.ADDON_NOTES`: supported, with nothing to list.
   - `ns.WhenAddonLoads(addon, fn)`: setup runs only once it has loaded.
   - `ns.FadeWithRows`, `ns.FollowOwnAlpha`, `ns.LeaveAlone`, `ns.FadeFoundByName`, `ns.AddScanner` + `ns.AddFoundFrame` + `ns.IsFaded` (unnamed or late frames).
   - `ns.HOVER_BY_RECT[name]`, `ns.NO_SECRET_ALPHA[name]`, `ns.AddPortraitFrame`, `ns.AddPowerBarFrame`, `ns.AddPetFrame`.
   - `ns.AddConflict`, `ns.AddFeatureYield` (Addon Conflicts), `ns.AddPlateAlpha` / `ns.AddPlateHidden` (its own nameplates), `ns.ClaimLinkPart` (FrameLinks.lua: chat parts and the like).

6. Report to the user in chat, short and plain:
   - what it is, which clients and version (and that it's the latest)
   - how it works, in a few lines: what a player sees, and what has to be set up before its frames show
   - **how the test sets it up**: what the ready recipe does by itself (which call or saved value), and what's left as your clicks (numbered, the names as on screen) or a place to be (a dungeon, a vehicle). Keep the clicks as few as the addon allows
   - per frame that matters: the row it would get or follow, and why
   - the traps found, each with file:line and the fix
   - the clashes, each with a suggested Conflicts row (or "leave it")
   - risks (taint, secret values, combat)
   - **a test per frame**: a short table, one line per frame or row: what proves it works (hidden by its row and stays hidden, comes back, hover brings it up, its own setting still works...) and how: the generic in-game test (Phase 3) checks hide, stay hidden, come back, mouse while hidden and "every frame on screen covered" by itself; anything else it can't see (a hover trap, its own mouseover or combat fade, a frame that only shows in a dungeon or a vehicle) gets its own step in one test-kit test (Dev/<Addon>SupportTest.lua, Phase 3 step 4), at most one real action from the user per step.

   If the player said what broke, lead with that one: cause, then fix. **USER RULE: we run the tests first.** When the addon is installed here, reproduce what broke before this report, without asking: queue the addon kit (Phase 3) or the addon's existing test on the current code (write its ready recipe first if it has none: that's test code), and state the cause from the log, not from reading code. Ask where any new player-facing control goes before adding it. Then **stop and wait for OK**.

## Phase 2: build (after OK)

1. Write or extend `Support/<Addon>.lua` in the style of the other Support files: a top comment saying what the addon is and how we handle it, plain-English comments, our names only. **Never copy the addon's code or data** into ours, only reference its frame names. If the change needs a new helper (as `ns.HOVER_BY_RECT` was), put it in Frames.lua or AddonSupport.lua with a comment, not inside the Support file.
2. **Its ready recipe**, from step 3's notes: `ns.TestKit.DefineAddonReady("<Addon>", { about, ready, make, putBack, guide })` at the top of `Dev/<Addon>SupportTest.lua` (a new file with just the recipe when it needs no test of its own yet; CinematicDev.toc only, next to the other support tests, before Dev/AddonTest.lua). Dev/TestKit.lua documents the fields. Rules:
   - `ready()` returns true only when every frame the test is about can show, else false and what's missing ("its guide window is closed");
   - `make(r)` does all it can by code: finishes or skips its installer through its own saved flag, turns on options that are off by default, opens its windows, loads its content. Each change r:Keep'd and undone in `putBack(extra)` (it runs after whichever test used it, the addon kit too). A value that only takes after a reload: set it, then `r:WaitFor` with a Reload button;
   - `guide` = only what code can't do, one click per line, names as on screen ("In its guide window, click Load guide"), and where to go for a state ("Stand in any dungeon entrance");
   - its parts in folders of their own (Polestar_Guides) go in the test's `addons` / `addonsLater` too, and a test of another feature that shows its frames calls `r:AddonReady` first: Polestar reloaded mid-run to turn its guides on, and its welcome window covered every shot (modelfade, 2 runs lost, 2026-12-28);
   - never "set it up" or "load something" without saying exactly how.
   Every test of the addon calls `r:AddonReady("<Addon>")` before it checks a frame. The addon kit's stages already do (after solo, before the probes); `/cine debug addontest` only says whether it's ready.
3. A new file goes in **both** Cinematic.toc and CinematicDev.toc, in the Support block (after AddonSupport.lua, near similar addons).
4. A newly supported addon also gets added to the lists in docs/guides/other-addons.html, docs/guides/cinemode.html, docs/guides/frames.html and README.md (alphabetical where the list is). New player-facing text is in American English. No esES/locale edits (they wait for the release).
5. Run `luacheck` and `python ~/bin/luacompile.py` on the changed Lua files. Remember the 200-local cap in big files, and that a line starting with `(` after an assignment won't load in WoW. Then `python -I Tools/addon-check.py`: every name the Support file uses must be found in the installed addon (a FAIL = a typo or a name it builds some other way: `NOT_CHECKED` in that file), and every named frame it makes must be covered (a MISS = one nobody decided: name it in the Support file, or add it to `Tools/offline/addon-frames/<Support>.txt` with why it needs nothing; create that list for the addon if it has none). Once the support is right, `--update` saves the addon as it is now as the baseline its next updates are compared with.
6. Go on to Phase 3. Don't commit. If a player reported it, draft the reply as one short plain-text block they can paste, once the test has passed.

## Phase 3: test in game

**First, the addon kit** (Tools/addon-kit/README.md): one self-running test that covers everything below and more. Queue it through the test queue, with no command to type:

```
python -I Tools/testqueue.py add addonkit <Addon> --session "<name>" --note "addon kit: <Addon> vs the baseline" --answers "<what this run must settle>"
(from the session's run 2 on: --why and --changed too, /test skill "The justification")
```

The test runs in stages: the baseline with no other addon, then the addon alone, set up by its ready recipe (its own clicks in the box only where code can't), with every probe, then its rows (the addon test, quick), then your addon list back. The user clicks Reload once per stage. A `ready <Addon>: no ready recipe` line, or a ready FAIL, means the recipe is missing or wrong: fix the recipe (and the notes), don't tell the user how to set the addon up in chat. On "check log":

```
python -I Tools/addon-kit/diff.py all <client>
```

That saves the baseline and judges the addon against it. Each FAIL is one of these:
- a difference no `ns.AddonKitExpect` declares, with the features on that frame named for you;
- a probe error;
- a rows FAIL, or a frame NOT COVERED;
- a stale baseline (another game build, or changed probes): rerun.

The support is done when this run is clean on every client the addon runs on.

The two commands below are still there for a focused look. Dev/AddonTest.lua has them, so the user only types them. Say which client, and give each command in its own code block.

1. **Alone with Cinematic** (recommended: another addon's frames or hooks can't muddy the result): `/cine debug solo <AddonName>` turns every other addon off and reloads. It keeps the addon's own parts (folders starting with its name), what it needs to load, the libraries it can use, and CinematicDev. At each login it shows what's on, and names anything else that still loaded. `/cine debug solo off` puts the user's addon list back and reloads. More than one addon: `/cine debug solo A B` (a clash between two).
2. **The test**: `/cine debug addontest <AddonName>` runs itself, with a lasting on-screen box saying what to do: target anything, fight something (it goes on when the fight ends), then hands off while it hides and shows each row the addon's frames fade with (its Addons page rows and the game rows its frames stand in for), with a screenshot of each hidden row. All along it lists every frame the addon made that draws on screen (told by the game's taint record, so unnamed and runtime frames count too), each covered by us, left alone, or **NOT COVERED**. `quick` skips the target and fight steps. CineMode is off for the run, back as it was after. The DONE box says to /reload and "check log".
3. On "check log": `python -I .claude/skills/test/read_log.py addonTest <client>` prints `CinematicDB.addonTestLog`, that session's dev error / BLOCKED lines and the screenshots taken since (open each), and archives the log; read the addon's own test's log the same way. Every `VERDICT ... FAIL` and every `NOT COVERED` frame is work: a frame NOT COVERED gets a decision like a Section 2 one (a row, a fade with its owner, `ns.LeaveAlone`, or listed in `Tools/offline/addon-frames/<Support>.txt` with why). A "by X from its field" owner only says who touched the frame: check before blaming the addon. A row that "has no frames" was off, its page off, or the frame wasn't made yet. Fix, then the same test again: no guess-fix loops, read the log first.
4. Steps from the per-frame test table the generic test can't do (a hover trap, its own fade, a frame that only shows in a dungeon or a vehicle): never a list of manual steps. Build them as ONE test with the test kit (`Dev/<Addon>SupportTest.lua`, `ns.TestKit.Define`; see the /test skill, step 4) in the same build as the Support file, so it runs in the same trip as `addontest`: its setup step calls `r:AddonReady("<Addon>")`, then it sets the rest of the addon's state itself, probes what it reads, screenshots each frame, and gives its own verdicts. Plan it with /test steps 1-3 first: `python -I .claude/skills/test/known.py <its frames> <game frames> <calls>` for what's already known (taint, fade traps, secret reads), and think past the run so the fix after it doesn't need another probe.
5. When it's all green: `/cine debug solo off`, and `python -I Tools/addon-check.py --update` for the baseline. Mark what the run proved in `Tools/addon-kit/addons/<Addon>.md` (the run id), and fix anything there the run showed wrong.
6. A bug in another addon's support that reached players: once fixed with an offline test, add it as a case to `Tools/addon-kit/misses/`. The test must fail on the code before the fix and pass now (`python -I Tools/addon-kit/misses.py <case>`). Also add the kind of check that would have caught it to the kit: a probe in `Dev/AddonKitProbes.lua`, or a check in the scan.
