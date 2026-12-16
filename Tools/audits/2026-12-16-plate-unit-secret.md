# Plate event units: the unit handed to GetNamePlateForUnit or compared, secret (fix card, Group C of Tools/secret-guard-review.md)
Fix: 14 sites took a plate event's `unit` (or a plate's unit token) and passed it to C_NamePlate.GetNamePlateForUnit, a table key or `==` with no secret check; each now skips a secret unit
Found by: review 2026-12-16 (Tools/secret-guard-review.md, "Group C result"), rule retail.events.secret-unit-arg
Code: Core.lua plate added; Effects.lua WakeFor, markerWatcher; Plates/PlateParts.lua, PlateSleep.lua, PlateRowLook.lua, PlateLayout.lua, NameRowLook.lua; Style/PlateCastStyle.lua, PlateHealthStyle.lua; AddonSupport.lua AfterPlateAdded, Support/DaylightUI.lua; Visions/CardMoments.lua Spot, HealVisionFrames.lua HealVisionPlateUnit, QuestMobs.lua IsQuestMob
Clients: both (same code; both tested)
Base: 38013cc6
Landed: c78625d6 (guards and tests); this card, the bench and the CELL keys per site came after it.

## Before / after
- Before: with a secret unit these lines raised (GetNamePlateForUnit(secret) errors, as a key, `==` and `:find` do) or used the secret unguarded. Event unit args were plain in 3 dungeon probe runs (0 secret of about 1,700), so no player has been seen to hit it; a battleground is untested. Cheap insurance, not a known cause.
- After: each site returns (or answers "no") when `issecretvalue(unit)`, and logs once a session under 'safety' (ns.NoteSecretSkip). A plain unit, nil, "player", "nameplateN": the same as before.
- SKIP only; nothing substitutes a value. Per site: Effects WakeFor answers true for a secret (what WakeForNow answers when the game will not say), without touching its memo; markerWatcher sets `all = true` (every plate's marks looked at, as for a plate not found); HealVisionPlateUnit and IsQuestMob answer false ("not one"; every caller treats false as the no-look path: Effects 1834, PlateParts 2574, TooltipParts 1358 and the QuestMobs plate loops); the others return before GetNamePlateForUnit.
- Declared state not given back for a secret unit (as today: the old code raised at the same line): PlateRowLook `applied` and NameRowLook `rowOf` entries of a plate whose REMOVED came secret stay until that plate's next add; PlateParts REMOVED cleanup; PlateSleep `pending`/`drawn`/`after`. The 0.5 s ticks and the next add redo them.
- Not touched (no evidence or no fix on the facts): castGUID compares (own castGUID plain 67 of 67), LowHealth `action` (not known if secret), UnitStyle 3341/3344, CVAR_UPDATE names, plate token fields.

## Who relies on the old behavior
- Players: none can rely on an error. Settings and saved profiles: none touched.
- Other features: callers of WakeFor (Core.lua tick wake, Effects targetWatch) get true for a secret, the answer for "the game won't say".
- Other addons: Support/DaylightUI.lua and AddonSupport.AfterPlateAdded callbacks are not run for a secret unit.
- Tests that encode it: none; Tools/offline/eventunitsecret.lua section 12 is new.

## States (the matrix)
Each site x event x unit kind, both clients. One CELL each: `error` (the old code raised), `used` (no raise offline but issecretvalue never asked: a key or compare), `skipped` (asked, nothing used it). GetNamePlateForUnit is wrapped in the test to raise on a secret as the game's does. Plain-unit cells are not in the table: unchanged.
Test: Tools/offline/eventunitsecret.lua forever
Test: Tools/offline/eventunitsecret.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| eventunitsecret | handler=12-AfterPlateAdded unit=secret | error | skipped |
| eventunitsecret | handler=12-Core unit=secret | error | skipped |
| eventunitsecret | handler=12-NameRowLook unit=secret | error | skipped |
| eventunitsecret | handler=12-PlateCastStyle unit=secret | error | skipped |
| eventunitsecret | handler=12-PlateHealthStyle unit=secret | error | skipped |
| eventunitsecret | handler=12-PlateLayout unit=secret | error | skipped |
| eventunitsecret | handler=12-PlateParts unit=secret | error | skipped |
| eventunitsecret | handler=12-PlateRowLook unit=secret | error | skipped |
| eventunitsecret | handler=12-PlateSleep unit=secret | error | skipped |
| eventunitsecret | handler=12-markerWatcher unit=secret | error | skipped |
| eventunitsecret | handler=12-CardMoments unit=secret | used | skipped |
| eventunitsecret | handler=12-HealVisionPlateUnit unit=secret | used | skipped |
| eventunitsecret | handler=12-IsQuestMob unit=secret | used | skipped |
| eventunitsecret | handler=12-WakeFor unit=secret | used | skipped |
| eventunitsecret | handler=12-targetWatch unit=secret | used | skipped |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one `issecretvalue` call before a line that cannot take a secret; the only change is for a secret unit, from an aborted handler to a skipped one at the same place. Not proven offline: that the game ever sends a secret unit on these events.
Cost: one issecretvalue call per plate event (about 100 a second in a crowd) and per WakeFor, IsQuestMob and HealVisionPlateUnit call; no garbage. Numbers: Tools/offline/eventunitbench.lua, reported with the commit.
