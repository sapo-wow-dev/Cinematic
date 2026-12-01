# Simulation recorder and replay bench: plan

Draft 2026-11-27, not agreed yet. Goal: see the whole addon working together
in real situations, measured, so the engine redesign (every job on the
cheapest of three engines: on an event, on a timed loop, on every frame) is
decided from numbers, not from reading code.

## Why

- The in-game profiler (`Profiler.lua`, `/cine debug cpu`,
  `Tools/perf/analyze.py`) gives real milliseconds, but every run is
  different (frame rate, players around, other addons), and the ledger has
  two baselines, both "CineMode, calm, solo". Cities, fights and flying were
  never measured.
- The offline stand-in (`Tools/offline/wow.lua`, 360 lines) loads the whole
  addon, but has no clock (`GetTime` is 0), runs no OnUpdates, fires no
  timers, and has no units, plates or chat. Tests fake one thing at a time
  by hand (`fightsfades.lua`, `calmplatesmatrix.lua`, `idletick.lua`).
- So nothing today can answer: in a busy city, what runs, how often, and
  what set it off?

## The parts

| Part | Where | What |
|---|---|---|
| 1. Recorder | `Tools/sim/recorder/` (an addon of its own) | Records what the game sends and what it would answer, while you play |
| 2. Converter | `Tools/sim/convert.py` | Turns a recording in SavedVariables into a scenario file, names hidden |
| 3. Replay bench | `Tools/sim/replay.lua`, on `Tools/offline/wow.lua` | Plays a scenario through Cinematic on the stand-in: clock, frames, timers, events, a world to ask |
| 4. Report | `Tools/sim/report.py` | Per scenario: what ran, how often, set off by what |
| 5. Calibration | in game + bench | The same scenario measured both ways; counts must agree |

None of it ships: `.pkgmeta` leaves `Tools/` out.

## 1. Recorder

A small addon of its own (`CinematicRecorder`), not part of Cinematic.

**Recorded with no other addons loaded** (the user, 2026-11-27): only the
recorder, so the recording is the game alone, the same for every profile
and every version of Cinematic, and also a baseline of how much the game
itself sends in each situation.

**With every game setting Cinematic can turn on, on** (the user,
2026-11-27). What the game sends depends on its settings, not on which
addons are loaded: in CineMode away from instances Cinematic switches every
nameplate on (`FORCED_PLATE_CVARS`, Effects.lua), so plate events fire for
units you'd normally have no plate for; Quest Vision switches interact soft
targeting on (QuestGlow.lua), which sends events of its own. A recording
with more events can be cut down in the replay; one with fewer can't be
filled in. So each recording has them all on, whatever the profile or the
place:

- **The list comes from the code.** Every game setting Cinematic changes is
  registered with `ns.CVarSet` (Core.lua:3459, `ns.cvarSets`: about 30 sets,
  some made per kind or per client). `Tools/sim/cvars.lua` loads Cinematic
  on the stand-in and writes each client's to `Tools/sim/recorder/CVars.lua`;
  its check fails when they differ, so the list can't drift.
- **Opposite sets: the side that sends more.** Some sets undo others ("All
  plates on" / "Plates off", "Quest soft targeting" / "Object icons hidden",
  "Offscreen plates on" / "off", combat text "on" / "off"). For a setting
  that changes what the game sends, the recorder takes the value that sends
  more (plates on, soft targeting on, offscreen plates on, floating combat
  text on). Settings that change nothing sent (camera follow, max zoom, the
  cursor, plate looks) are set to Cinematic's value too, so the game looks as
  it would; `cvars.lua` marks which is which, and a new set with no mark
  fails its check until someone decides.
- **Made sure of, not just set.** After setting each one the recorder reads
  it back. It holds them: on `CVAR_UPDATE` (the game or a key changing one)
  it sets it again and notes it. Secure ones can't change in a fight, so
  `/simrec start` refuses there. A setting this client doesn't have is
  skipped and listed. The header lists every setting with the value it held
  through the recording, and any that didn't take; a recording with one that
  didn't take is flagged, not used.
- **Yours back after.** Your own values are kept in the recorder's
  SavedVariables at `/simrec start` and put back at `/simrec stop`, or at the
  next login after a crash or disconnect, as Cinematic does.
- **The replay cuts down.** On the bench, `SetCVar` from Cinematic is
  recorded; where Cinematic would have a setting at the "send less" side
  (plates switched off once all are faded, plates for one kind off in an
  instance), the bench drops the events the game wouldn't have sent
  (`NAME_PLATE_UNIT_ADDED/REMOVED` for those units, soft target events).
  Each such rule is written down with the setting it follows; a setting
  that changes what's sent with no rule yet is on the asked-not-modelled
  list.

Only watches: `RegisterAllEvents` and reads. It never replaces or wraps a
game function (that would taint the UI).

Recorded:

- **Events:** every event with its arguments and time. The combat log through
  `CombatLogGetCurrentEventInfo`.
- **Snapshots:** the state Cinematic asks about, on each event and every few
  frames, as changes from the last snapshot:
  - units: player, pet, target, focus, mouseover, party/raid, every
    nameplate unit: GUID, name, level, class, reaction, health, power,
    auras, casting, in combat, dead
  - you: in combat, moving, mounted, flying, on a taxi, resting, zone and
    subzone, instance type, group
  - the screen: cursor position, mouse buttons and modifier keys, which game
    windows are shown, chat input open
- **Frame times:** each frame's length, so the replay can run at the real
  frame rate.
- **A header:** client and build, date, length, average frame rate, the
  game settings set (which sets, and the values), the addons loaded (should
  be the recorder alone: a warning if not), and a note you type.

Secret values (fights on retail and Forever) are recorded as "secret", so the
replay hands back secret values in the same places.

Names and chat: other players' names, guilds and pets become stand-ins
(`Player17`, the same one each time), chat text becomes `x`es of the same
length. Your own character becomes `You`. Rates and timing stay; content
goes. (Done in the converter, so a raw recording never leaves your machine.)

Use: `/simrec start <name>`, `/simrec mark <text>` (a line in the recording,
"pull starts"), `/simrec stop`. `/reload` or log out to write it.

Limits: SavedVariables are written only on reload or logout, and a dungeon
pull's combat log can be thousands of lines a second. Recordings stay short
(30-120 s), and the recorder stops itself past a size cap and says so.

## 2. Scenario files

`Tools/sim/scenarios/<name>-<client>.lua`, one table, made by the converter:

- `header`: as above
- `units`: id -> the unit's lasting facts (name stand-in, class, level...)
- `frames`: frame lengths
- `stream`: in time order, each entry an event (`t, event, args...`) or a
  snapshot change (`t, unit, field, value`)

Committed (no names, no chat), so every check run can use them.

## 3. Replay bench

Extends the stand-in. What it adds:

- **Clock:** `GetTime`, `debugprofilestop`, `time` move with the scenario.
- **Frame driver:** each recorded frame, OnUpdate on every *shown* frame
  (the game runs none on hidden ones), in the order they were set.
- **Timers:** `C_Timer.After`, `NewTimer`, `NewTicker` fire when due.
- **Events:** sent from the stream at their times, to frames registered for
  them, `RegisterUnitEvent` filters applied.
- **World:** the unit and player state from the snapshots; the game
  functions Cinematic calls answer from it (`UnitHealth`, `UnitExists`,
  `InCombatLockdown`, `C_NamePlate.GetNamePlates`, `GetCursorPosition`...).
- **Plates:** a plate frame per nameplate unit, made and taken away with
  `NAME_PLATE_UNIT_ADDED/REMOVED`.
- **Asked, not modelled:** every game function Cinematic calls that the bench
  doesn't answer from the world is counted and listed. That list says what
  to model next, and a scenario with an important one on it isn't trusted.

## 4. Report

Per scenario, for the whole run and per second:

- OnUpdates active per frame, by who set them (the loop labels
  `Diagnostics.lua` already keeps)
- runs of each job (the `ns.Profiled` names), and what set each run off:
  an event (which), a timer, a frame
- event handler calls per event
- calls into the game, by function (`SetAlpha`, `SetCVar`, plate calls...)
- timers made
- the asked-not-modelled list

Kept as `Tools/sim/baseline-<scenario>.txt`, so a change shows as a diff.
Once the engine redesign sets targets ("standing still in a city: no
per-frame loop"), they become checks that fail.

## 5. Calibration

The scenarios are recorded without Cinematic, so calibration is a second,
separate run: the same situation played again with Cinematic (and its
profiler) on, as close as can be (same place, same time of day). The
profiler counts calls per section; the bench, replaying the recorded
scenario, counts the same sections. The two runs aren't the same minute,
so it's rates (calls per second) that are compared, not totals. Where
the counts disagree by more than a few percent, the bench is wrong and gets
fixed before its numbers are used. A scenario that hasn't passed this isn't
used for decisions.

## Scenarios

| Name | What you do | Length |
|---|---|---|
| city-still | Stand in a busy capital: plates, crowds, chat | 60 s |
| city-walk | Walk through it | 60 s |
| quest-solo | Open-world questing, a few solo fights | 120 s |
| dungeon-pull | One group pull, start to finish | 60 s |
| flight | Mount and fly across a zone | 90 s |

Forever first. Retail next, for secret values and its newer events.

## What it won't do

- Real milliseconds: the stand-in isn't the game. Time comes from the
  in-game profiler; the bench counts work.
- The game's own side: Blizzard's code doesn't run, the plate system,
  drawing. Calls into the game are counted, not run. What the game's code
  did to its frames is replayed from the recording (step 6b), not worked out.
- Taint and protected frames: nothing is protected on the stand-in.

## Steps

1. **Probe** (one in-game run, `/test`; built 2026-11-27: `/cine debug
   simprobe`, Dev/SimProbeTest.lua on the recorder's core Tools/sim/recorder/SimCore.lua,
   ledger Tools/tests/sim-probe.md): on Forever and retail,
   every setting in the list set and read back (and which change what's
   sent), `RegisterAllEvents` and its cost, the combat log on Forever, how big
   60 s in a city is, what reads as secret in a fight. Engine rules for the
   answers.
   Done in three runs (2026-11-30 to 2026-12-01, Forever; ledger): every
   answer in the engine rules.
2. **Settings list** (`Tools/sim/cvars.lua`), **recorder** and
   **converter**: the five scenarios recorded on Forever, no other addons.
   Built 2026-11-30 from run 1's answers:
   - `Tools/sim/cvars.lua` writes `Tools/sim/recorder/CVars.lua` (75
     settings a client: the side that sends more where sets disagree, a mark
     per set from the engine rules; `--check` fails if stale or a set has no
     mark).
   - `Tools/sim/recorder/` is the addon CinematicRecorder: `SimCore.lua` (the
     core, also loaded by CinematicDev for the probe), `CVars.lua`,
     `Recorder.lua` (`/simrec start <name> [note] | mark | stop | status |
     list | delete | every <s> | combatlog on|off`). Events by
     RegisterAllEvents; a unit's changes written just before the event about
     it; snapshots every 0.2 s (player, target, focus, mouseover, pet, every
     plate by token, you, the cursor); each frame's length; settings held
     and yours put back (at the next login after a /reload too); stops at 300
     s or 4 MB. Saved as it records: one cut off by a /reload is kept up to
     there (2026-12-01; before, a /reload before /simrec stop lost it).
     How to record: Tools/sim/recording-guide.md. The combat log's payload is off by default (`combatlog on`);
     Forever sends addons no combat log (simprobe run 3).
   - `install.py` links it into the game's AddOns folder (a junction, as
     CinematicDev's).
   - `Tools/sim/convert.py` writes `Tools/sim/scenarios/<name>-<client>.lua`,
     names and chat hidden, refusing a flagged recording (`--force`).
   - Proof: `Tools/offline/simrecorder.lua` (record on the stand-in,
     convert, play on the bench).
   Not yet: the bench runs at a fixed frame rate (a recording's frame
   lengths unused) and ignores the combat log's payload entries.
3. **Clock, frame driver, timers** on the stand-in: Cinematic runs a
   recorded minute with no world (everything asked is listed).
   Built 2026-11-27, ahead of the recordings: `Tools/sim/bench.lua`
   (`lua5.1 Tools/sim/run.lua <scenario> [client] [fps] [profile]`), on the
   repo's game data (`Tools/sim/gamedata.lua`: the engine rules, each
   client's API docs and console settings, the last two from the user's PC).
   Each behaviour names its engine rule and how far it's tested; the rest are
   listed as assumptions with the probe that settles them (simprobe step 1
   tests the frame ones). Synthetic scenarios (`Tools/sim/synthetic.lua`:
   idle, city, fight) test the bench until recordings exist; their numbers
   aren't findings. Check: `Tools/offline/simbench.lua`. Plates, chat
   windows, camera zoom and a minimal Edit Mode are modelled; the rest of
   step 4's world comes with the recordings.
4. **World and plates** from the snapshots, the asked-not-modelled list
   worked down.
5. **Report** and baselines. Built 2026-12-01 ahead of the recordings:
   `Tools/sim/report.lua` plays every scenario in Balanced, Cinema and
   Subtle into `Tools/sim/baselines/<scenario>-<profile>.txt`. Each report
   ends with the **engine map** (step 7's input): every job (each
   `ns.Profiled` section, and each OnUpdate, handler or timer not inside
   one), how it's set off now, runs a second, the share of frames it runs
   in, the share of its runs that change anything on screen (a call setting
   something other than it last set), no-op calls and reads a second, the
   events likelier just before its changing runs, and a proposal from
   thresholds the report prints (keep on the frame loop / off it, on these
   events or a timer / asleep when idle / a cooldown for a busy event).
   Checked in Tools/offline/simbench.lua on frames of known behaviour.
6. **Calibration** of every scenario. Built 2026-12-01: `/cine debug
   simcalibrate` (Dev/SimCalibrateTest.lua, queued like any kit test)
   records a minute standing in a city and a minute questing with
   Cinematic on, its profiler counting each section's calls the same
   minute (not a second run in the same place: the same minute, so the
   counts must match). `python -I Tools/sim/convert.py --calibration`
   writes `Tools/sim/scenarios/calibrate-*.lua` (the profiler's counts in
   the header), and `Tools/sim/calibrate.lua` replays each on the bench
   with the player's own saved settings (Bench.New opts.saved) and sets
   each name's runs a second against the game's: within 10% ok, else OFF,
   written to `Tools/sim/calibration/<scenario>.txt`. Offline proof:
   `Tools/offline/simcalibrate.lua`.
   First results (2026-12-01): city 40 of 66 names ok, quest 57 of 110. The
   gap was the game's own UI: the bench had none of the game's frames (every
   one Cinematic looked up was the stand-in's one shared stub) and no
   working `hooksecurefunc`, so its fades, hovers and hooks never ran.
6b. **The game's frames and calls** (built 2026-12-01, the user's "A then B"):
   - Recorded: at a stream's start the frames Cinematic fades (the
     calibration: its entries; `/simrec`: the paths in
     `Tools/sim/recorder/Frames.lua`, from the last calibration), their
     parents and the status bars in them, are mapped (`Core.MapFrames`: path
     by `GetDebugName(true)`, kind, name, parent, shown, alpha, rect, scale,
     mouse, OnUpdate; at the end, the stream's events each is registered for).
     As it goes: their shown changes (`s frame:<path> shown`), the game's
     calls on them (`SetAlpha`; a bar's `SetValue`, `SetMinMaxValues`,
     `SetStatusBarColor`) and on the global functions Cinematic hooks
     (`h <target> <args>`, a frame argument as `F:<path>`), and what the mouse
     is over (`s cursor focus`). Cinematic's own calls are left out by who
     called (`Core.OwnCall`: the stack's first caller in its folder), counted
     in the header (`ownCalls`): the bench runs those itself.
   - Converted: `frameMap` carried into the scenario; `--calibration` also
     writes `Tools/sim/blizzard/<client>.lua` (the bench's stand-ins for a
     scenario with no map) and the recorder's `Frames.lua`.
   - Bench: stand-ins from the map before Cinematic loads (globals and parent
     keys, place, scale, alpha, shown, events, an OnUpdate where the game had
     one); `hooksecurefunc` for real; a frame's alpha kept and its rect used
     for `IsMouseOver`; `GetMouseFocus`/`GetMouseFoci` from the recording;
     the game's calls replayed (`Bench:GameCall`: the original as the
     game's, not counted as Cinematic's, then its hooks); chat filters run
     per window registered for the event. They run none of the game's own
     code, only what the recording says it did.
   - Proofs: `Tools/offline/simbench.lua` ("the game's frames") and
     `Tools/offline/simcalibrate.lua` (mapped, written, Cinematic's own told
     apart, converted, stood in for and replayed). Not covered: frames made
     after the map (a raid joined mid-minute).
   - Since (2026-12-01, against qb238): shortcut fields and the parts they
     point at mapped (`keys`), bars' color, value and range, unit frames'
     `unit`; every global Cinematic hooks, by name or through a list, made a
     function on the bench and recorded; calls whose caller the game won't say
     written as `u` and replayed as the game's; Edit Mode closed on the bench
     (its stub read as open: nothing faded); modifier keys from
     `MODIFIER_STATE_CHANGED`; the cursor read every frame; each mapped
     frame's shown state looked at each snapshot (the game shows some from
     C); event table arguments as `j:<JSON>` (UNIT_AURA's updateInfo); a
     nameplate template (`plateMap`, the first plate's parts) each bench
     plate is built from; `header.sinceFight` (a fight played that long
     before the minute); chat messages added to their windows as the game's
     `AddMessage`; each scenario replayed in a process of its own.
   - Then (against qc9ec, the fight minute alone): `C_NamePlate.
     GetNamePlateForUnit("target")` finds your target's plate; units'
     friend, controlled, can-attack, classification and tapped read (and
     worked out from reaction and GUID for older recordings); `UnitReaction`
     either way round; the game's chat window lines (`AddMessage`, text as
     x's) recorded and replayed; the buff icon walk's `arg` parameter renamed
     (lupa's Lua 5.1 hides a parameter named arg in a vararg function, the
     game's doesn't). Fight minute: 87 of 110 names within 10%.
   - The calibration is two tests now, one place each: `simcalfight` and
     `simcalcity`.
7. **Use:** the measured map of the whole addon (every job, its engine now,
   its trigger, its cost) and the shared-state table (who writes and reads
   `ns.lastCinematic`, `ns.framesWake`, `ns.scene`...) for the engine
   redesign plan.

## Open questions

- ~~Does Forever have `RegisterAllEvents` and `CombatLogGetCurrentEventInfo`?~~
  RegisterAllEvents yes; no combat log at all for addons on Forever (rules
  forever.events.registerallevents, forever.combatlog.no-getcurrenteventinfo):
  its recordings have none, and the replay sends none there.
- ~~Record with Cinematic on, off, or both?~~ No other addons, with
  Cinematic's game settings for the scenario (the user, 2026-11-27).
- ~~Which profile's settings?~~ All of them on, the side that sends more;
  the replay cuts down to the profile being measured (the user, 2026-11-27).
- Which settings change what the game sends (beyond plates and soft
  targeting)? Step 1's probe checks the ones `cvars.lua` can't decide.
- The bench on both offline runtimes (`lua5.1` and `run.py`'s lupa), or one?
