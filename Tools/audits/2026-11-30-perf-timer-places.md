# Profiler timers: each where its time is, one label per handler (fix card)
Fix: timers on the wrong call or shared by different handlers, so their rows missed the biggest path or mixed three costs
Found by: audit 2026-11-28 (profiler audit C1 and D)
Code: Style/UnitStyle.lua (DressFrame, later.GameSet, the health SetValue and UnitFramePortrait_Update hooks); Style/CombatTextStyle.lua (three OnEvent handlers); UI/CooldownRing.lua (watcher); FadeDetached.lua (ns.SyncDetached); Diagnostics.lua (SyncFeatureLoop callers, ns.featureGate); Profiler.lua (its last line)
Clients: both
Base: HEAD

## Before / after (rows of a CPU recording; players see nothing)
- "Unit frame dress" timed Dress only; ns.RefreshUnitStyle called DressFrame directly (~1.25 ms a call, twice per
  target/focus/roster change): its biggest path untimed. Now DressFrame itself is timed under the same label (one
  wrapper: Dress -> DressFrame and RefreshUnitStyle both go through it). New timers: the By-health SetValue hook
  "Unit health color", the UnitFramePortrait_Update hook "Unit portrait dress", later.GameSet "Unit frame game set".
- "Combat text" named three handlers: now "Combat text: totem casts" (every unit's casts), "Combat text: your hits",
  "Combat text: target hits" (renamed with the user's OK, 2026-11-30: trend matching for "Combat text" ends).
- "Drain ring watcher" timed the OnUpdate, a call every frame (average ~60x too small); the event path (a full Update
  on every player UNIT_AURA / absorb / cast) untimed. Now it times each Update, from both (same label, OK'd).
- "Detached parts walk": the first walk (up to 1.5 ms) ran inline from ns.SyncDetached, in SetEntryAlpha's row.
  Now timed under its own label there too (a part of SetEntryAlpha's section).
- "Feature loop gates" timed only the 1 s sweep; ns.WakeFeatureLoop, ns.RunFeatureLoopSoon and each loop's wake
  function ran the gate untimed. Now each gate run is timed, from all of them (calls: one per loop per run).
- "Unit power keep" listing itself: fixed in the profiler (card 2026-11-30-perf-self-nested.md). Its callback's
  Dress still shows as its part "Unit frame dress" (a flat profiler's view, not changed).

## Who relies on the old behavior
- Players: nothing changes: each wrapper calls the same function; not recording it costs one check.
- Other features: CooldownRing's Update is also ns.CooldownRingUpdate (unchanged). ns.SyncFeatureLoops still exists
  (Profiles call it after a load) and now runs each gate through ns.featureGate.Sync.
- Tests that encode it: Tools/offline/newtimers.lua: its checks unchanged (Unit frame dress and Feature loop gates
  still made once at load), 11 added (old code: all 11 fail; new: PASS both clients).

## States (the matrix)
No kit matrix: what changes is which code a label times, not an outcome a cell could read (the wrappers return what
they wrap). The check is Tools/offline/newtimers.lua forever/retail (each new label made, the old shared one gone,
each wake through the timed gate), plus Tools/offline/check.lua (the addon loads, both clients).

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none (see States) | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: each wrapper passes its function's values through; while recording, a gate run from an event is now a section or
a part of the event's section (its time moves out of "not timed"). Not proven offline: the rows' figures in game;
the next normal run (ledger).
