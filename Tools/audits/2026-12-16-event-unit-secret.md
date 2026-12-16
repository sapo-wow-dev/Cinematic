# Event handlers: the event's unit argument secret (fix card, Group B of Tools/secret-guard-review.md)
Fix: ten handlers used an event's `unit` with only a type check (index, key, compare); each now skips when the unit is secret
Found by: review 2026-12-16 (Tools/secret-guard-review.md, U-E1/E2/E3), rule retail.events.secret-unit-arg
Code: Effects.lua nearFrame; Plates/PlateParts.lua counter, watcher, healthWatch; Plates/PlateGuild.lua watcher; Frames.lua durability and pet watchers; Visions/QuestGlow.lua, QuestMobs.lua, HealVisionFrames.lua, EmoteVision.lua
Clients: both (the rule is retail's; Forever runs the same code, so both are tested)
Base: 5532a8fa

## Before / after
- Before: with a secret unit these lines raised an error (index, table key) or compared a secret. An error in an OnEvent handler reaches the game's handler; 5 the same in 3 s suspend Cinematic. Which events send a secret unit is NOT KNOWN: no log or rule names one. These guards are cheap insurance, not a known cause.
- After: the handler returns (or skips only the line that used the unit) when `issecretvalue(unit)`; the first skip of each is logged once under 'safety'. A plain unit, nil, "player", "nameplateN", "partyN": the same as before, tested.
- Guard rule used: only lines Lua itself cannot take are guarded (an index, a table key, a compare). A unit passed on to a game call (C_NamePlate.GetNamePlateForUnit, UnitIsUnit) is left alone: whether the game accepts a secret there is NOT KNOWN, and a guard there could stop a path that works today. Those stay in Group C, with the one in-game run.
- SKIP only: nothing proceeds with a substitute. Where the old code stopped at the first use (an error), the skip returns at the same place, so what ran before it still runs and what came after it still does not.

## Who relies on the old behavior
- Players: none can rely on an error. Plain units behave as before.
- Settings and saved profiles: none touched.
- Tests that encode it: none; Tools/offline/eventunitsecret.lua is new (fails on the old code, passes after).

## Trace per handler (what ran before the unit line, what runs after it today, state touched)
| # | Handler (file:line when written) | Unit use | Before the unit line | After it today (secret) | State touched | Skip |
|---|---|---|---|---|---|---|
| 1 | Effects.lua nearFrame OnEvent (~4466) | `unit == "player"`; keys of nearKinds/nearLevels/nearPlates/nearEnemies/nearSeen | nothing (the unit is the first use) | the whole handler aborted | those five tables, nearSync, the near-fade loop's wake | return at the top when secret. Declared: a plate added with a secret token is not entered in the enemy list until the next whole-list read (same as today's abort). A route that makes the handler read the whole list instead is a proceed: Group C |
| 2 | PlateParts.lua counter OnEvent (~4551) | `markCheck.units[unit]` key | `markCheck.up` already counted | the wake of the When-check loop (`(was == 0) ~= (up == 0)`) aborted | up, units | return right after the count, before the key: the count stays as today, the wake stays skipped as today (the loop's gate re-reads up within a second). Declared: units list misses that plate (as today) |
| 3 | PlateParts.lua watcher OnEvent (~4654), UNIT_FACTION and UNIT_THREAT_SITUATION_UPDATE / UNIT_TARGET | `unit:find("^nameplate")`, `SELF_UNITS[unit]` key | GROUP/ROLES branches have no unit; THREAT/TARGET need TargetArrow > 0 and the aggro rows | FACTION: error at `unit:find`, aborted; THREAT/TARGET: marks not refreshed | marks (RefreshTargetArrow, RefreshMarks) | FACTION: return when secret; THREAT/TARGET: `not Known(unit)` joins the condition that already returns when it fails. ADDED/REMOVED/other events: UNCHANGED (the unit goes only to GetNamePlateForUnit and tostring: Group C) |
| 4 | PlateParts.lua healthWatch OnEvent (~5051), UNIT_HEALTH / MAXHEALTH / HEALTH_FREQUENT, every unit | `unit:find("^nameplate")` | the Fill tick's On() check (it still unregisters first) | error at `unit:find` on every health event of that unit | none | `or secret` joins the line that already returns for non-plate units. The hottest handler: see Performance |
| 5 | PlateGuild.lua watcher OnEvent (~870), ADDED / REMOVED / UNIT_NAME_UPDATE | `unit:find("^nameplate")` | the PLAYER_REGEN_ENABLED branch has no unit | error at `unit:find` | titles, titleTried, serviceMatch, titleUnit (cleared for the plate) | `Known(unit)` (the file's own) joins the line that already returns for non-plate units |
| 6a | Frames.lua durabilityWatcher OnEvent (~10586), UNIT_INVENTORY_CHANGED (unfiltered) | `unit == "player"` | nothing | compare result unknown (error or false) | Check() of the durability alert | a secret unit counts as "not player": no Check(), the same as another unit's event |
| 6b | Frames.lua petWatcher OnEvent (~10627), UNIT_PET (unfiltered) | `unit ~= "player"` | nothing | as 6a | Check() of the pet icon | a secret unit returns, as any non-player unit does |
| 7 | QuestGlow.lua plate look events OnEvent (~1483) | `glow.plateIndex[unit]`, `glow.recheck[unit]`, `glow.givers[unit]` keys; `unit == "player"` | the gates (listening, FeatureOn, OldWay, ask age) | the key read aborted; for UNIT_QUEST_LOG_CHANGED the compare | recheck, givers, the rescan timer | secret ADDED/REMOVED: return after the gates; secret UNIT_QUEST_LOG_CHANGED counts as "not player" (no rescan) |
| 8 | QuestMobs.lua tokenWatcher OnEvent (~776) | `tokenAnswers[token] = nil` key | nothing | the key write aborted (the TARGET branch needs no unit) | tokenAnswers | skip only that line when the token is secret; nothing follows it for these events |
| 9 | HealVisionFrames.lua plateWatch OnEvent (~1569), NAME_PLATE_UNIT_REMOVED | ReleasePlate(unit) (plateLayers[unit]), plateParts/plateSeen/keptLevels[unit] = nil, `hoverUnit == unit` | nothing | aborted at the first key | the plate's layers (alpha put back), plateParts, plateSeen, keptLevels, hoverUnit | skip the REMOVED branch when secret. Declared: that plate's faded layers are not given back by this event (as today; the tick every 0.5 s redoes all plates) |
| 10 | EmoteVision.lua LevelChanged (~2450), UNIT_LEVEL, Level moment ticked | `unit:find("^party%d")` | nothing | aborted | levels table | return first when secret |

Note: `==` and key writes on a plain table with a secret do not raise offline (plain Lua); the test uses the tripwire "issecretvalue was asked about the unit" for those. The game's own `==` / key behavior: NOT KNOWN.

## States (the matrix)
Each handler x event x unit kind, on both clients: the secret unit and the plain ones (nil, "player", "nameplate1", "party1": the units that handler uses). One CELL each, printed by the test: outcome `error` (the handler raised), `used` (no error offline, but issecretvalue was never asked: the secret was used as a key or compared, which plain Lua cannot catch), `skipped` (issecretvalue asked, nothing used the secret), `ok` (plain unit, no error). Plain cells are the same before and after, so they are not in the table. The test also keeps its PASS/FAIL checks (state asserted per handler) and the tripwire.
Test: Tools/offline/eventunitsecret.lua forever
Test: Tools/offline/eventunitsecret.lua retail

## Meant to change
Every secret-unit cell of the ten handlers. Before is `error` where plain Lua raises on the old line (index), `used` where it only used the secret as a key or compare.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| eventunitsecret | handler=1-Effects unit=secret | used | skipped |
| eventunitsecret | handler=2-PlateParts unit=secret | used | skipped |
| eventunitsecret | handler=3-PlateParts unit=secret | error | skipped |
| eventunitsecret | handler=4-PlateParts unit=secret | error | skipped |
| eventunitsecret | handler=5-PlateGuild unit=secret | error | skipped |
| eventunitsecret | handler=6-Frames unit=secret | used | skipped |
| eventunitsecret | handler=7-QuestGlow unit=secret | used | skipped |
| eventunitsecret | handler=8-QuestMobs unit=secret | used | skipped |
| eventunitsecret | handler=9-HealVisionFrames unit=secret | used | skipped |
| eventunitsecret | handler=10-EmoteVision unit=secret | error | skipped |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: each guard is one `issecretvalue` call before a line that cannot take a secret. The one change in behavior is for a secret unit only, from an aborted handler to a skipped one at the same place. Not proven offline: that the game ever sends a secret unit on these events; that `==` on a secret errors.
Cost: one issecretvalue call per event in 1, 2, 4, 5, 6, 7, 8, 9, 10 and per THREAT/TARGET event only after the aggro-row test in 3; no garbage. Numbers: see the Group B report (Tools/perf).
