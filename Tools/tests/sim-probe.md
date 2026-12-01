# Simulation recorder probe: test ledger
Goal: know, before building the recorder (Tools/sim-plan.md), which of
Cinematic's game settings change what the game sends, whether every event
(the combat log too) can be heard, what a city minute weighs, and what reads
as secret in a fight.
Code: Tools/sim/recorder/SimCore.lua (the recorder's core, free of Cinematic:
the recorder addon and CinematicDev both load it; moved from Dev/ 2026-11-30),
Dev/SimProbeTest.lua (`/cine debug simprobe`), Tools/offline/simprobe.lua
(offline proof). The recorder built on it: Tools/sim/recorder/Recorder.lua,
proof Tools/offline/simrecorder.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does `frame:RegisterAllEvents()` work, out of combat, with no BLOCKED? | forever | YES: 8 kinds, 69 events in 8 s, blocked +0. Way A | run 1 step 2; rule forever.events.registerallevents |
| Q2 | Does RegisterAllEvents bring the combat log on Forever? | forever | NO: in a fight, 1842 events and neither COMBAT_LOG_EVENT_UNFILTERED nor _INTERNAL_UNFILTERED; no BLOCKED. By name: forbidden | run 3 step 7; rules forever.combatlog.no-getcurrenteventinfo, forever.events.registerallevents |
| Q3 | The combat log's payload: readable (secret?) | forever | NO reader at all: CombatLogGetCurrentEventInfo nil, C_CombatLogInternal nil at runtime (the docs list it), IsCombatLogRestricted true. The recorder records no combat log on Forever | run 1 context line; run 3 step 7 |
| Q4 | Each `ns.cvarSets` setting: on this client? Takes? Does our own SetCVar fire `CVAR_UPDATE`? | forever | 63 sets, 147 settings: 116 took and read back, 0 didn't, 31 not on Forever (12 names). CVAR_UPDATE on every change, none on a same-value write (one exception, explained in the rule). Names any case | run 1 step 3; rules forever.cvar.absent-names, forever.cvar.cvar-update-on-change, forever.cvar.names-any-case |
| Q5 | Which sets change what the game sends, and which events, by how much | forever | Friendly player plates on (and Duel plates, the same setting): UNIT_AURA 0 > 5.7/s, UNIT_POWER_FREQUENT 0 > 4.3-5.5/s, UNIT_POWER_UPDATE 0 > 2.3-2.9/s, plate add/remove 0.1-0.2 > 0.45-1.2/s. Quest soft targeting and Fishing reel: PLAYER_SOFT_INTERACT_CHANGED 0 > 1.8/s and 0 > 0.8/s. Every other plate set: nothing steady (switch bursts only). Fight sets: open (step 7 skipped) | run 1 steps 5, 6; rules forever.plate.settings-events-sent, forever.softtarget.interact-events-sent |
| Q6 | Do the "change nothing sent" sets (camera follow, zoom, cursor, weather) really change nothing? | forever | YES, nothing (13 sets together, 3 rounds) | run 1 step 4; rule forever.camera.settings-send-nothing |
| Q7 | A city minute, every send-more setting on: events a second by kind, bytes a minute, the recorder's own ms a second | forever | run 2, clean (no outside writes): 26.8 events/s (UNIT_POWER_FREQUENT 6.2, WORLD_CURSOR_TOOLTIP_UPDATE 4.1, UNIT_POWER_UPDATE 3.2...), 111 KB a minute with snapshots every 0.2 s of 40 plates, the recorder 5.5 ms a second (about 0.14 ms a frame at 40 fps). The recorder's cap (4 MB) holds about 36 minutes of that | run 2 step 5 |
| Q8 | In a fight: which reads are secret, which events carry secret arguments | forever | reads: yours UnitHealth, UnitPower, GetUnitSpeed (11/12) secret; the target's health, max health, power, max power secret; names, GUIDs, levels, reaction, threat plain; auras error. Secret-argument events: UNIT_COMBAT alone (71/71, run 3). A plate unit's reads in a fight: NOT KNOWN (run 3 had no plate up: enemy plates were off in the player's settings and the probe holds none; out of runs) | run 2-3 step 7; rule forever.unit.fight-reads |
| Q9 | Does something set a setting while Cinematic is paused? | forever | YES. ns.Suspend (Core.lua:4756) stops the tick, the orbit and the director only. At 18:54:15 the AFK camera (a camera script, Camera/CameraScripts.lua) started with Cinematic paused, held cameraYawMoveSpeed and cameraZoomSpeed (cameraZoomSpeed written x727) till you moved at 18:56:41; Shoulder Cam (Camera/ShoulderCam.lua) moved test_cameraOverShoulder (x293) then too. Neither checks ns.IsSuspended. The A/B windows (to 18:54:10) were before it: clean. A product bug too (a safety stop doesn't stop them): its own session. Run 2 watches for it (simprobe foreign lines, a FAIL if any) | run 1 main log 18:54:15-18:56:52 |
| Q10 | SoftTarget settings in a fight | forever, retail | NO: protected, BLOCKED even writing the same value. New question: the game's secure flag marks only SoftTargetEnemy, SoftTargetInteract and SoftTargetInteractRange of the SoftTarget* ones (Q14) | rule forever.softtarget.cvars-protected-combat |
| Q11 | OnUpdate on a frame shown under a hidden parent? Hidden itself? No parent? | forever | only up a shown chain: under a hidden parent 0, hidden 0, shown 15, no parent 15 in 1 s | run 1 step 1; rule all.frame.onupdate-visible-only (tested) |
| Q12 | Within a frame: OnUpdates in the order made? After(0) from an OnUpdate: same frame or next? Tickers, events? GetTime fixed? | forever | YES, settled: each frame runs the After(0)s asked the frame before (in the order asked), then a ticker, then the OnUpdates newest frame first (dcbaTDCBA, 45 of 52 frames); events at the frame's start or end; GetTime fixed (226/226). The bench now does this | run 2 step 1; rule all.frame.in-frame-order (tested) |
| Q13 | The console's whole settings list | forever | 1800 settings (82 secure, 4 read-only), 76 commands: Tools/engine/api/forever-cvars.txt | run 1 step 1 -> Tools/engine/cvars.py |
| Q14 | Is the console's secure flag what a fight blocks? (the bench uses it as the block list) | forever | YES (same-value writes): flagged nameplateMaxDistance blocked; unflagged SoftTargetIconGameObject, SoftTargetNameplateInteract, nameplateShowEnemies not. Rule forever.softtarget.cvars-protected-combat narrowed to the flagged ones; the bench takes the flag as the block list | run 2 step 7; rule forever.cvar.secure-flag (tested) |
| Q15 | More than 40 plates up in a busy city? | forever | NO: 40 is the cap; GetNamePlates 40 and tokens to nameplate40 the whole minute | run 2 step 5; rule forever.plate.count-cap |
| Q16 | The fight sets (combat text, numbers): do they change what's sent? | forever | can't say: their A/B in fights is noise (each pull sends differently: DAMAGE_METER, UNIT_HEALTH rates moved with the pulls). Marked "unclear" in Tools/sim/cvars.lua; the recorder holds them on (the larger value), so nothing is missed | run 2 step 7 |

## Plan tree
- Q1/Q2 (step 1): all events heard and no BLOCKED -> the recorder uses
  RegisterAllEvents (way A). BLOCKED or nothing -> way B: a list of events
  (every event Cinematic's code names, plus the common ones), switched to in
  the same run for the steps after, so run 1 still answers Q5-Q8. Then
  needed: how to get the combat log at all on Forever (the chat tab's |K
  tokens are unreadable: rule forever.combatlog-chat.k-tokens), so the
  recorder records without it there.
- Q3: readable -> recorded; secret -> recorded as secret (the replay hands
  secrets back); missing -> combat log left out on Forever.
- Q4: a set that doesn't take or isn't there -> listed in the recorder's
  settings file as "not on <client>".
- Q5/Q6: each set gets "changes: events..." or "nothing sent"; that's the
  `cvars.lua` mark the plan asks for, and the replay's cut-down rules.
  Unclear (noisy) -> it shows as "unclear" with its counts, and a longer A/B
  of just those is run 2's (with `r:Proven` on the rest).
- Q7: the recorder's size cap and how often it snapshots come from it.
- Q8: the replay's secret list.
- Q9: interference seen -> that setting's result is marked unreliable and the
  holder is named from the log; the recorder (no Cinematic) won't have it.

### Where run 1 took the tree
- Q1 YES -> way A: the recorder uses RegisterAllEvents. Still needed (run 2):
  the same in a fight, and the combat log through it (Q2, Q3).
- Q3 missing (no CombatLogGetCurrentEventInfo) -> new branch, run 2 step 7:
  - the internal event heard and C_CombatLogInternal.GetCurrentEventInfo
    reads -> the recorder records it (secret fields as secret);
  - heard, the read blocked or erroring -> recorded as "a combat log event
    came" with no payload;
  - not heard -> the combat log left out on Forever (the replay says so).
  IsCombatLogRestricted is logged with it, for the rule.
- Q4 -> the 12 absent names go in the recorder's settings file as "not on
  forever" (rule forever.cvar.absent-names); the bench reads nil for them.
- Q5/Q6 -> no bundle changed what's sent, so nothing to split: the bundles
  are proven as they are. The cut-down rules: friendly player plates and
  soft interact are the only send-more settings out of fights.
- Q7 -> redo the minute clean (run 2 step 5, the A/B proven: about a minute).
- Q9 YES -> the AFK camera and Shoulder Cam keep running while paused: a
  product fix (ns.Suspend gating them) in its own session; run 2 names any
  write the probe didn't make, and the recorder addon (no Cinematic loaded)
  never has it.
- Q12 partly -> run 2 reads whole frames; the bench's frame driver changes to
  what it shows (it now runs OnUpdates in the order made, not what was seen).
- Q14 (new) -> flag = block list: the bench keeps using the flag, the rule is
  tested; not the same -> the bench takes the block list from the rules.
- Q15 (new) -> the recorder's plate snapshot cap.

## Done (2026-12-01)
Every question answered but one: a plate unit's reads in a fight (not
known; the recorder records plates' reads as they come, "?" for secrets, so
nothing depends on it). Three runs, every step proven: a plain run asks
nothing; `/cine debug simprobe full` re-runs it all (it writes three
unflagged settings in a fight, which block nothing).

## Run 3 (2026-12-01): the fight only, the last run allowed
Run 2 answered the frame order, the clean city minute, the plate cap, the
fight's secret reads and the fight blocks; it couldn't answer the combat log
(Q2, Q3) or the secret-argument events (Q8) because the step put them last,
after 6 settings A/B each needing a fight on for 36 s, with no countdown:
the user fought past 4 minutes and skipped it (reported: "its not stopping.
no timer"). The test's fault. The step is rebuilt: the combat log window
first (20 s of fighting, counted down in the box), then the reads (12 s,
the target's own plate when no other is up), the A/B and fight writes
proven. A plain run is now this step alone: about 35 seconds of fighting.
If the combat log is still not answered after run 3, the recorder ships
with it off on Forever (it is off by default already) and the rule says
not known.

## Run 2 (2026-11-30): what it asks
**Restart the game first**: the core moved to Tools/sim/recorder/SimCore.lua
(a new path in CinematicDev.toc), so a /reload alone would leave the probe
without it.
A plain `/cine debug simprobe` runs only what's open (r:Proven on the rest):
step 1 the frame sequence (hands off, 2 s); step 5 the city minute (stand
still about a minute in a busy city); step 7 the fight (about 4 min: mobs one
after another or a training dummy). Steps 2, 3, 4, 6 proven. The fight step
also writes four settings with the value they have (FIGHT_WRITES), so a
BLOCKED or two is expected and doesn't fail the step (blockedOk).

## Run 1: run 2026-11-30 as qbd49 (Forever), built 2026-11-27
Built from a cloud session with the user away, so not queued: the queue file
(Dev/TestQueueList.lua) is local to the user's PC. To run it: pull the
branch, **restart the game** (new files in CinematicDev.toc), then
`/cine debug simprobe` (or queue it from a local session:
`python -I Tools/testqueue.py add simprobe --session sim --needs "a busy city, quest objects or NPCs, mobs"`).
The log is `CinematicDB.simProbeTestLog` (`read_log.py simProbeTest`).

What it asks (Tools/testscan.py): steps 1-4 hands off (about a minute, out of
fights, anywhere; step 1 is the engine step for the replay bench: frame
timing and the console's settings list); 5 a busy city, stand still about 7 min (10 A/B units, then
the minute weighed); 6 walk slowly among quest objects or NPCs about 2 min;
7 fight about 4 min (mobs one after another or a training dummy).

Proven offline (Tools/offline/simprobe.lua, Forever, retail, and with
RegisterAllEvents blocked): every step runs and passes; the settings that
change what's sent are found and the others aren't; every game setting is
put back and Cinematic resumed. The offline world is made up: it proves the
test's logic, not one game fact.

Learned building it (no game needed):
- Grouping sets by their labels put "Friendly player bars on" (a plate
  setting) with the camera ones; the bulk A/B caught it offline. Sets are
  grouped by their settings' names now (`nameplate*`, `UnitName*` plates;
  `SoftTarget*` soft; combat text, selection circle, find yourself fight).
- The dev copy registers test-only sets ("NPC title test", "Rule check",
  "Plate range test"...): marked dev, not A/B tested.
- 26 plate sets one by one would be 16 minutes standing still: alike ones
  are tested together (Names over heads 13, Instance plates off 3, Plate
  looks 3; Game's numbers on 3, off 3). A bundle that changes what's sent is
  split in run 2, with `r:Proven` on the rest.

After the run: `python -I Tools/engine/cvars.py` (the settings list into
Tools/engine/api/forever-cvars.txt for the bench), the frame answers into
rules all.frame.onupdate-visible-only and all.frame.in-frame-order (tested,
or changed), and the bench's ASSUMPTIONS list trimmed to match.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-11-30 | qbd49 (`/cine debug simprobe`, Forever 71139, Stormwind) | Q1, Q4, Q5 (out of fights), Q6, Q9, Q11, Q13; Q12 partly. 9 pass, 1 fail (the CombatLogGetCurrentEventInfo verdict: a fact, now a log line), 1 skip; errors +0, blocked +0 | Q2, Q3, Q8, fight sets: step 7 skipped (Skip step 27 s after it asked; why not known). Q7: the AFK camera ran in the minute and plates capped at 40 (the test's fault). Q12: the probe placed callbacks from A, assuming A ran first (the test's fault) |
| 3 | 2026-12-01 | qd74e (plain: step 7 only; Forever 71139, Westfall) | Q2, Q3: no combat log for addons; Q8 secret-argument events (UNIT_COMBAT). 1 pass, 1 fail; errors +0, blocked +0. The FAIL is real and not the probe's: Cinematic's fight sound rules (Visions/CombatSoundRules.lua) wrote Sound_AmbienceVolume x7 while paused (no ns.IsSuspended check), passed to the safety-stop session | a plate's reads in a fight (no plate up). Budget reached: 3 runs. Every step now proven |
| 2 | 2026-12-01 | q4678 (plain: steps 1, 5, 7; Forever 71139, Stormwind, 40 fps) | Q7, Q12, Q14, Q15, Q16; Q8 reads. 3 pass, 1 skip; blocked +1 (the probe's own secure write, known.lua simprobe-fight-secure-write) | Q2, Q3, Q8 secret-argument events, a plate's reads: the fight step's combat log window was last and the step was skipped after 4 min (the test's fault: too long, no countdown; reported by the user) |
