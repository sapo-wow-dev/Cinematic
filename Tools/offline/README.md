# Offline tools

The addon loaded outside the game, for checks and for looking at the profile modules. They need Lua 5.1
(`sudo apt install lua5.1`) and run from the repo root. Not packaged (`.pkgmeta` leaves `Tools` out).

Without Lua 5.1 (Windows), run any of them through `run.py` instead, which uses Python's lupa (`pip install lupa`):
`python -I Tools/offline/run.py Tools/offline/check.lua`. It runs each client's part through itself too, so nothing
looks for `lua5.1`. (Don't put a `lua5.1` stand-in on PATH: Windows asks what to open it with.)

- `wow.lua`: a stand-in for the game. Frames keep their parent, scripts, events and text; any other API call or global
  hands back a do-nothing stub.
- `load.lua`: loads a .toc's files in order on the stand-in, then fires `ADDON_LOADED` and `PLAYER_LOGIN` as a fresh
  install, so every options page is built.
  It also keeps what the load cost in `wow.loadCost`: per file, the ms to compile and run it, the Lua KB made and
  the frames; per login event, its handlers by the file that made their frame.
- `checkkit.lua`: the checks' shared helpers, for every new check: PASS / FAIL lines and the end, game time with its
  timers, a click, finding a control by its setting. Its head shows how to use it; `checkkitcheck.lua` is its test.
  `checklint.py` (at every commit) refuses a check that makes its own copy: the old ones are in
  `checklint-baseline.txt` and only go down.
- `loadcost.lua [forever|retail] [Cinematic.toc] [top]`: the addon's startup cost on the stand-in, from load.lua's
  figures. Shows the costliest files, the ADDON_LOADED and PLAYER_LOGIN handlers by file, and each part's code
  (`ns.Module`) and language pass (`ns.OnLanguage`) by file, plus the rest of Locales.lua's handler. Lua work only:
  the game's side of a call isn't in it (read the frames count with it). Exits 1 if a file is missing or the
  figures don't add up.
- `pagecost.lua [forever|retail]`: what the settings pages make at login on the stand-in: frames and regions per
  page, their share of all the addon makes, and what opening each page made on first open adds.
- `lazyaudit.lua [forever|retail] [piece ...]`: what making a settings page on first open would break: per piece
  of the login build, the ns keys other files read, globals, events, hooks and timers; then every event,
  update, Why tab and Refresh with the waiting pages unbuilt (Tools/lazy-pages-plan.md). Exit 1 on a problem.
- `lazypagefailmatrix.lua [forever|retail]`: a settings page whose build stops partway (an error, or the game's
  "script ran too long") is put back: its ns calls as before, the /reload note shown, its icons and tabs doing
  nothing, and another page made meanwhile kept. HUD, Nameplates, Nameplate Style; made when opened and ahead.
- `lazysearch.lua`: settings pages made on first open, both clients: the main search shows Searching... and makes
  the waiting pages over frames, then the same matches as with every page made; a hub's General switch makes
  only its hub's pages, with the same page switches as with every page made.
- `templateparts.lua` (opt-in, not on by default): frames made from a game template get the template's real parts.
  - That means `frame.Icon`, `.Spark`, `.Text`, the child frames, and each part's atlas or file, size, layer,
    anchors and hidden flag. Without it, the stand-in hands back a stub or nil.
  - The parts come from the game's own XML: `Tools/engine/templates.py` makes
    `Tools/engine/api/templates-<client>.lua` from the console's `exportInterfaceFiles code`. That file is
    git-ignored, since it's Blizzard's data.
  - To use it: `dofile("Tools/offline/templateparts.lua").Use(client)` in load.lua's onInstall. It returns nil and
    why when there's no file.
  - Check: `templatepartscheck.lua`. It covers a hand-made recipe, then the game's recipes when they're there (else
    SKIP): TargetSpellBarTemplate's parts, and the addon's player, unit and plate cast samples built from their game
    templates instead of the drawn fallback.
- `refusingframe.lua`: one frame that can't be measured (`Kit.Refuse`, checkkit.lua) among the others, through the fades,
  hover, pin, picker, row outline and Inspect. A feature that walks frames that aren't ours gets a step there.
- `check.lua`: `lua5.1 Tools/offline/check.lua` runs the profile modules' checks (ProfileModules.lua) on both clients
  and both builds. It exits 1 on any problem. CI runs it on every push (`.github/workflows/checks.yml`).
  It also compares each built-in profile's settings, retired ones too, with `profile-settings-<client>.txt`, so a
  change to a module or a choice shows in every profile it reaches. When that change is meant, run it with
  `--update` to save the new settings, and commit the files with the change.
- `sweep.lua`: `lua5.1 Tools/offline/sweep.lua <forever|retail>` runs the settings sweep (Dev/Sweep.lua) on the
  stand-in: every page opened, every setting changed and put back. The stand-in's stubs make FAIL lines of their own,
  so they're compared with `sweep-baseline-<client>.txt` and only new ones fail it; `--update` saves this run's as
  the baseline. `SWEEP_DEBUG=1` prints one raw line per erroring code line.
- `noaddons.lua <forever|retail> [--all]`: no other addon's support runs while that addon isn't loaded. Loads with
  no other addon in (their globals missing), every page on, then runs every update loop, timer and event (stand-in
  nameplates, CineMode off then on) and counts each call into a `Support/*.lua` function or a function named after
  a supported addon: each is a LEAK line with its callers, to gate with `ns.AddonUp(name)` (AddonSupport.lua). It
  fails too if the drive missed a hot path (frames, plates, plate fades, minimap reveal), and checks addons loading
  late (after Cinematic, after login): `ns.AddonUp` says so at once and Questie's support runs on the same paths
  again. About 30 s a client. `NOADDONS_SECONDS` sets the drive's length, `NOADDONS_PROGRESS=1` prints its steps
  and slow or stuck handlers.
- `partyflicker.lua`: a stand-in for DaylightUI's party tile dimming itself by a secret range answer
  (SetAlphaFromBoolean), checked against our fade: its dim kept while not faded, our fade back at once while faded.
  An optional .toc argument runs it on other code (a copy with an older Frames.lua, say).
- `boxwords.lua <forever|retail>`: a number box that shows words (Letterbox Style's How long, "With the UI" at 0)
  holds and fits its whole text, with the game's letter cap kept on the stand-in.
- `previewwatchon.lua`: the dev copy watches the Style previews by itself from login (Dev/PreviewWatch.lua), logs
  their moves, and stays off once turned off.
- `tooltiplocation.lua`: the Tooltips page's Location row. A party member's zone on their short tooltip goes
  by it, apart from Spec and class, and a full tooltip's faction line under the class isn't taken for the zone; the
  update starts Location as Spec was set.
- `tooltipnowait.lua`: the Tooltips page's No wait for list (Quest objective mobs) with the tooltip's unit
  secret, as in a fight on WoW Forever: by the unit frame's unit, else the mouseover and the target or plate
  that is the same unit; nothing taken from an unreadable UnitIsUnit.
- `bufftimercopy.lua [forever|retail]`: Close the gaps' copied buff timers (Frames.lua ns.MirrorBuffs) against
  stand-ins of the game's icons, every order of their updates: a copy never says another buff's time.
- `fightbuffs.lua [old]`: a fight's new buffs on WoW Forever (UI/FightBuffs.lua) on a stand-in of the game's
  AuraContainer: Rejuvenation cast from cat form, procs, refreshes, the ignore list, a container that errors, retail
  without it, and its in-game test (`/cine debug fightbuffs`) through the kit. `old`: the way before, which must fail.
- `testkit.lua`: the test kit (Dev/TestKit.lua) through `/cine debug kitcheck` with pretend time, both clients: every
  step passes, context and probe lines (mana secret on Forever), the undo put back at the end, on a stop and at the
  next login after a cut-off run, CineMode kept off and back after. Copy it for a kit test's own offline run.
- `uncovered.lua`: the dev copy's uncovered-frames finder (Dev/Uncovered.lua, `/cine debug uncovered`) on a copy
  of Forever's LB prompt hung on the raid-style party box: listed by its global path as the game's; a faded member,
  its plain parts, windows, tooltips, empty boxes and our own frames not; a part ignoring its frame's fade listed;
  who made a frame read off the call stack; the kept list once per frame across looks; list, clear and the slash
  command a slice at a time. Both clients. Its game-code half is `Tools/uncovered.py` (`--selftest`, `--update`).
- `simprobe.lua`: the simulation recorder's probe (Dev/SimProbeTest.lua, `/cine debug simprobe`, ledger
  Tools/tests/sim-probe.md) on a small pretend world: game settings that hold their values, plates sent while plates
  are on, soft target events while soft targeting is on, city chat, fights with secret reads and the combat log.
  Every step runs on Forever and retail, the A/B finds the settings that change what's sent and no others, everything
  is put back and Cinematic resumed; a third run has RegisterAllEvents blocked and checks the fallback (way B); a
  fourth is a plain run (proven steps left out) with a stand-in AFK camera writing a setting, which the probe names.
- `simgarbage.lua`: the replay bench held to the game's garbage: the druid's standing-still minute
  (calibrate-still-forever) played with the dev copy's saved settings through Tools/sim/garbage.lua, against the
  game's rows kept in the test (perf qdb57 and its icon walk step, q28c9): each row brought within 2x a call stays
  so; the rows still off are listed with why. SKIP with no saved settings on the PC.
- `simcalibrate.lua`: the calibration tests (Dev/SimCalibrateTest.lua, `/cine debug simcalfight`,
  `simcalcity` and `simcalstill`, one place each) on the stand-in: the minutes recorded with the profiler's counts, Cinematic's own
  settings writes left out, then Tools/sim/convert.py --calibration and Tools/sim/calibrate.lua comparing them on
  the bench (5-second minutes, ns.simCalibrateSeconds).
- `simrecorder.lua`: the recorder (Tools/sim/recorder, `/simrec`) end to end on the stand-in: a recording with its
  settings held and put back, a setting changed by something else held again and flagged, each unit's changes
  written before the event about it, secrets as "?", a cut-off recording closed at login; then Tools/sim/convert.py
  (names hidden, the flagged recording refused without --force) and the replay bench playing the scenario.
- `simbench.lua`: the replay bench (Tools/sim/bench.lua) checked: its game behaviours one by one (OnUpdate only up a
  shown chain, timers, unit-filtered events, the combat log forbidden by name on Forever, SoftTarget settings blocked
  in a fight, secrets erroring on arithmetic, plates made and gone, Forever's settings: any case, CVAR_UPDATE on a
  change only, a missing one nil), then Cinematic through the synthetic scenarios in
  Balanced, Cinema and Subtle on both clients: no errors, no safety stop, every loop named, CineMode as each profile
  says in a fight, and the same report twice.
- `simcoverage.lua`: the bench's coverage of the game's own UI work (Tools/sim/coverage.md): OnShow and OnHide as
  frames come into view and go through their parents (Tools/sim/blizzard/scripts.lua), set against the answer
  `/cine debug simhere` logs in the game; a game frame's OnShow hook run by the recording's Show; the recorder
  writing every game function Cinematic hooks, the cast bars, tooltip and SetUnit; a key the test presses for you
  written as the game's; Tools/sim/coverage.lua's report.
- `simask.py` (Python, `python -I Tools/offline/simask.py`): Tools/sim/ask.py, the bench-first command, reading a
  question's situation, what's asked and the ref, picking the plainest recording that holds it, and saying what it
  can't answer and which recording is missing.
- `testqueue.lua`: the test queue (Dev/TestQueue.lua) with kitcheck as the queued test, both clients: the offer at
  login, Run all with a result line and a log copy per id, a name that isn't a kit test passed over, Stop queue,
  a test's Reload button carrying the queue over, a /reload of your own cutting it off, tidy and clear. The
  sessions' side, `Tools/testqueue.py`, has its own `selftest`.
- `healtworules.lua`: Heal Vision's Unit Frames and Nameplates tabs each have their own Show in rule (frames start in
  dungeons and raids, plates everywhere but cities), the saved rules' once-only update and the page's Reset.
- `keepaurasupdate.lua`: Heal Vision's Debuffs: Show while hidden is on for new installs and Reset, off for players
  from before (Migrations.lua's keepAurasOffV1): their settings, role tabs' copies, saved profiles and reset points.
- `healauras.lua`: Heal Vision's Debuffs: Show while hidden tick (healVisionKeepAuras, on for a new install): raid-style members faded by their parts,
  not whole, their aura icons and forbidden parts left at full, the game's own frame alpha left alone; the page's tick found and clicked on; and
  `/cine debug healauras` (Dev/HealAurasTest.lua) through to DONE, settings and the row's rule put back. Both clients.
- `loopsoff.lua`: a feature loop runs no update loop with its page off, even with the page's rows ticked, and
  starts again with the page (Heal Vision's kept going every frame). And the settings pages made ahead wait while
  `/cine debug loops` measures, so their time isn't counted as the loops'.
- `chatdefault.lua`: the Chat page's Show just those messages copies lines only with the game's own chat; with
  EllesmereUI's, ElvUI's or Glass's window (a chat window link claim), Chattynator or DaylightUI's chat a message
  shows the window.
- `chatdefaultkit.lua`: /cine debug chatdefault through the kit with pretend time, the game's chat (a copy) and
  DaylightUI's chat loaded (the window, no copy): every verdict passes, settings and CineMode put back.
- `zonecardnewzone.lua`: /cine debug zonecard 10 (New zone off by default) through the kit on both stand-ins, pretend time and card fades: passes, fails for a player still on, puts back.
- `newzonedefault.lua`: the New zone card off to start with and turned off once by the update (here, profiles, reset points), so a new zone gets Discovered's small card ("DUN MOROGH", 2026-11-23); ticked again it stays on.
- `discoverinstance.lua`: out of a dungeon, the game's zone name still the dungeon's a few seconds: no card for it (the big New zone card for "Stormwind Stockade", 2026-11-23); a new zone after still gets New zone's, a dungeon new to you Discovered's. Optional .toc argument runs it on older code.
- `cardwait.lua`: the Rested card waiting while DaylightUI's zone title shows (ns.AddCardWait), on a clock of its
  own: waits, shows once the title's gone, gives up after 8 s, no wait without the title or for other cards.
- `cooldownnever.lua`: the Cooldown Manager page's Icon shows Never. The mode read back for a spell, its override, a
  group and a numbered line; the dropdown and profiles carry it; and the ready pass fades a Never icon (a
  flashing one too) while an Always one beside it stays.
- `cooldowngrid.lua`: the Cooldown Manager page's grid: place groups across, cells per row (UI/CooldownRules.lua,
  UI/CooldownGrid.lua, in place of the numbered lines), the page's clicks, and the update from lines.
  Fitting by Combat and Location or CQL, top to bottom with the row's own dropdown last, a spell's lines before its
  bar's, buffs too; a typed rule back into the dropdowns; the page's block adding, moving, deleting and lighting the
  line in use; the ready pass fading by a line; and the update turning saved situations into lines.
- `followhudsteps.lua`: followtest's beside, chain and combattext steps run whole with the real follower, on frames that
  have places (the game's stack, a scratch layout, a cast, the combat text), and made to fail: before queueing them.
- `layoutstackmatrix.lua`: the Cinematic layout's lift of the game's bottom stack (cast bar, Cooldown Manager, swing
  timers) over our bars, every state: settings on and off, pet and stance bars, fights, switches, old saved copies,
  CineMode, Frames follow you, retail. `powerbarskit.lua`: hrtest's
  powerbars step run whole, and failing on the old dip. `layoutstackkit.lua`: welcomewin's stackup, stackfight and oldcopy steps run whole, and
  made to fail: before queueing them. Both on `layoutstackgame.lua`, the game's own placing (not a check itself).
- `combattextfollowgate.lua`: the Follow HUD's Floating combat text row with nothing to move (off, or WoW Forever): no
  event listened for, no text hooked; ticked mid-session on retail it works.
- `combattextkeep.lua`: Combat Text Style's game-number settings kept as its rows say: a reset of the game's options
  (an outside write) put back, Game's handing them over, the page off and Keep yours letting go; a plain "your
  change wins" set still lets go.
- `givebackhold.lua`: the plate and name settings the Nameplates rows wrote, given back at logout: past a hold of
  ours (CineMode's "All plates on") into its saved value, not over it; your own value kept for the account, not a
  character (the old per-character one moved over at login, kept while any character has a row value, forgotten
  after); the Game Settings page's Yours column given back after.
- `servicefardim.lua [forever|retail]`: the Friendly NPCs tab's "Far, behind walls" slider (nameServiceFarDim):
  past 28 yards only Service NPCs names fade to it while their plates are dimmed; near ones hide; none in fights.
- `minrangefar.lua [forever|retail]`: Smart Style's Out of range with a least-range spell on the bars (a warrior's
  Charge, 8-25): within 8 yards counts as in range (its most range counts), out of fights and in them.
- `notchgap.lua <forever|retail>`: full-screen effects (ns.CoverWorld: letterbox, tint edges, death screen, Focus,
  low health, teleport) reach up over a Mac's camera notch strip above UIParent, at UI scale 1 and 0.8, and come back
  down when it goes.
- `macnotch.lua <forever|retail>`: a real card beside the camera notch of each MacBook Pro in Dev/FakeNotch.lua, from
  the game's raw answers, at three UI scales; and the dev copy's Fake camera notch the same size, on and off.
- `reload.lua <forever|retail>`: our reloads (QoL/Reload.lua). Forever, where ReloadUI from our code is blocked: a
  popup that reloads gets a secure /reload button over the right button, whose click runs the popup's work without
  our ReloadUI, and with no such click it says to type /reload. Retail: ReloadUI as before, nothing covered.
- `castlook.lua <forever|retail>`: a cast bar's These bars pick of the other kind's game look (PlateCastStyle.lua's
  GameAs/DressAs) on the style lab's real-layout stand-in: put on (border, name, icon as the game lays the other kind
  out) and taken off again (every anchor, size and justify back).
- `gryphons.lua`: parts that ignore their frame's alpha follow our fade (FadeDetached.lua). Action bar 1's
  gryphons on Forever, made to ignore EndCaps' alpha by another addon (FlareUI 6.13): the HUD's Action bar art row
  and the Overrides tab's Hide still reach them (kept down if that addon raises them, following a half fade, handed
  back after). And any faded frame: another addon's detached part follows it, Cinematic's own stays, /cine why
  says who detached it.
- `loosesurvey.lua`: `/cine debug loose` (Dev/LoosePartsSurvey.lua, step A of Tools/loose-parts-plan.md) on the
  dev copy: finds exactly the parts under faded frames that ignore their alpha (regions, children, deeper ones),
  not frames with a row of their own or our own detached parts, counts secret answers apart, changes no alpha.
- `menurows.lua`: menu title/divider rows our code adds (ns.MenuTitle / ns.MenuDivider) aren't blocked in a fight on Forever (gamepad mode on or off), and stay the game's own rows on other clients
- `quietblock.lua`: Settings opened in a fight with Forever's gamepad UI: its blocked lines are known by their stack
  (our pick + SetSecureValue) and kept out of the dev error box, a pick from any caller marks the fight, and the
  game's own Escape > Options still shows (Tools/errors/known.lua `settings-pick-in-fight-gamepad`).
- `matrix.lua`: the audit kit's state matrix (`/audit` skill, `Tools/audit.py`, fix cards in `Tools/audits`). A test
  lists the states a behavior reads (dimensions), returns one outcome per combination (a `CELL` line each) and pins
  every cell (PASS/FAIL; an unpinned cell FAILs). `python -I Tools/audit.py diff <test> [client] --base <ref>` runs the
  same test on the old code and the new and FAILs on any changed cell no fix card declares.
- `zonecardmatrix.lua [forever|retail]`: the game's zone, subzone and territory lines around a Zone card, 32 states
  (place, last card up or gone, within the gap or after, Subzone row, Territory tick); the first matrix (fix card
  `Tools/audits/2026-11-23-zone-card-gap.md`).
- `Tools/prerelease.py` (one folder up) runs these checks and the rest side by side before a release, and reads the
  in-game `/cine prerelease` results from the saved settings.
- `export.lua`: `lua5.1 Tools/offline/export.lua > profiles.json` writes the options pages and their sections, the
  modules and the built-in profiles as JSON, for mock-ups and the like.
- `stylebacklinks.lua`: each Style page's gear back to its settings page (ns.SettingsIcon) and each settings
  page's palette to its Style page (ns.StyleIcon), opened, checked against its table and clicked; a new Style hub page
  fails till it's in the table.
- `pagebynamematrix.lua`: a settings page opened by name (a link, favorite, search result) shows that page with the
  window closed, open elsewhere or on its own line; the left list's line still opens its first tab.
- `skyridetabsmatrix.lua`: each Skyriding Cam tab shows its own slider names and no other tab's (retail).
- `hublasttab.lua`: the tab last open under each settings icon (db.hubLastTab) kept through a /reload and a loading
  screen, forgotten by a real login, so each icon opens on its own page after a logout. One item's pages (`forget` in
  HUBS: Card Settings, Card Style, Card Sounds, Trigger Settings) are never saved: their icon opens its list page.

- `modulesall.py [--quick] [--part <name>] [--limit <s>]`: the parts check (`modules.lua`: each part left out, then back, the rest of the addon still working). 28 chains (part x toc x client) of on, off, back, three at a time, a line per phase, a limit per phase ("STUCK:"), a total; the full set takes about 4 minutes, `--quick` (forever, Cinematic.toc) about 1 minute. Running `modules.lua` with no arguments hands over to it. `modulesbreaks.py` runs deliberate breaks through it (a frame made while left out, a part's global read at load, always-loaded code calling into a part, a Style file calling Atmosphere at load, and a control with nothing broken): each must fail, the control must pass.
