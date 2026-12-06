# Rules: the state words asked after their event, not each working out (fix card)
Fix: with a rule naming ghost, dnd, vehicle, pet, leader, raidgroup, maxlevel, aggro, shapeshifted, stealthed, warmode, sanctuary, contested, scenario, delve or mythicplus, the rule facts asked the game on every full working out (up to 10 a second, 2 idle), though the game sends an event as each changes
Found by: audit 2026-12-06 (CQL: how the Show in rows' words are checked)
Code: Frames.lua: ns.StateWords (the words taken out), ns.RuleFacts (stealthed taken out), new ns.AddEventFact entries (polledBefore), the event facts' OnEvent and ns.ReadEventFacts
Clients: both
Base: 17015527

## Before / after
- Before: each of these words asked its game call on every full working out while a rule named it.
- After: asked once, then after its event (or a loading screen), and on each working out for 0.5 s after one (ns.eventFacts.settle). The events: ghost PLAYER_DEAD/ALIVE/UNGHOST; dnd your PLAYER_FLAGS_CHANGED and a fight's end; vehicle your UNIT_ENTERED/EXITED_VEHICLE, VEHICLE_UPDATE; pet your UNIT_PET; leader PARTY_LEADER_CHANGED and the roster (and /cine debug group's key); raidgroup the roster; maxlevel PLAYER_LEVEL_UP, PLAYER_LEVEL_CHANGED, your UNIT_LEVEL; aggro your UNIT_THREAT_SITUATION_UPDATE and a fight's edges; shapeshifted UPDATE_SHAPESHIFT_FORM(S); stealthed UPDATE_STEALTH, UPDATE_SHAPESHIFT_FORM; warmode your PLAYER_FLAGS_CHANGED, WAR_MODE_STATUS_UPDATE; sanctuary and contested the three ZONE_CHANGED events; scenario, delve and mythicplus a new area, the difficulty, SCENARIO_UPDATE and the keystone's start, end and reset. Each word reads as before (secret = false).
- Their events don't cut the facts' hold short (unlike the 2026-11-25 entries): some come many times a second (UPDATE_SHAPESHIFT_FORM, the roster in a raid) and they're registered whether a rule names a word or not. A change still shows within the hold (0.1 s, 0.5 s idle), as when polled.
- ns.perfOld.eventWords: polled each working out as before (Dev/PerfTest.lua, garbagecut).

## Who relies on the old behavior
(`python -I Tools/audit.py refs StateWords AxisWords ElitesNear CastingRuleOn`, read every hit.)
- Players: rules naming these words (Show in rows' Edit rules, triggers' Only if). Same answers, read after the game says they changed.
- Other features: none read these fields straight from the facts.
- Other addons: none.
- Tests that encode it: Tools/offline/statewords.lua changed its stubbed answers with no event and read them at once (polled): it now sends the game's events with each look (expectation change, below). Dev/MouseWordsTest.lua's state step reads ns.RuleFactsAll in game, where the events come: unchanged. The engine rule ui-frames delve's source line names the entry now (no rule change).

## States (the matrix)
The states: the game's answer off or on as the cell starts, then nothing new or the answer flipped with its event. A rule names the word in every cell. Client fixed per run.
Test: Tools/offline/eventfactsmatrix.lua forever
Test: Tools/offline/eventfactsmatrix.lua retail

## Meant to change
(The matrix's rows for these words are new in this commit: on the old code each reads right=true polled=yes; leader and the off cells reading nothing new read polled=no there already.)
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| event-facts-ghost | word=ghost | * | * |
| event-facts-dnd | word=dnd | * | * |
| event-facts-vehicle | word=vehicle | * | * |
| event-facts-pet | word=pet | * | * |
| event-facts-leader | word=leader | * | * |
| event-facts-raidgroup | word=raidgroup | * | * |
| event-facts-maxlevel | word=maxlevel | * | * |
| event-facts-aggro | word=aggro | * | * |
| event-facts-shapeshifted | word=shapeshifted | * | * |
| event-facts-stealthed | word=stealthed | * | * |
| event-facts-warmode | word=warmode | * | * |
| event-facts-zonepvp | word=zonepvp | * | * |
| event-facts-scenario | word=scenario | * | * |
| event-facts-delve | word=delve | * | * |
| event-facts-mythicplus | word=mythicplus | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/statewords.lua | every check (Facts() sends the words' events) | a stubbed answer changed with no event read at the next look | the game's events sent with each look, as the game sends them with a change | user, 2026-12-06: "Yes, OK both" |

## Risk
low-medium: a word whose answer changes with no event of those listed would read its old answer until a loading screen. Not proven offline: that each event really comes on both clients as the answer changes (aggro's UNIT_THREAT_SITUATION_UPDATE for you, maxlevel's level read after PLAYER_LEVEL_UP, delve's difficulty after entering). For the test skill's run: the mousewords state step, and a shapeshift / stealth with a rule naming each.
