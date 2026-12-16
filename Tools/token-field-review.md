# plate.namePlateUnitToken review (2026-12-16, read-only search, no addon code changed)

Why: secret probe run 4 (q6b2f, commit 8db5821b), Forever, solo dungeon: `plate.UnitFrame.unit` plain 98 of 98,
`plate.namePlateUnitToken` nil 98 of 98 (rule `forever.plate.unitframe-unit-plain-token-field-nil`).
Earlier, same finding: rule `forever.plate.unit-token` (2026-12-08, q931c/qd2c6) says Forever keeps the unit in
`plate.unitToken` too (unitToken read: 40 plates, 0 with no unit). Not read in this search: whether any site reads `.unitToken`
(grep of shipped dirs: only PlateCopy.lua sets `auras.unitToken` on its own copy, not a read of a game plate).
Earlier reports: memory test-steps-library (btpsupport lost runs q0b35, q0863 to a Dev wait counting by this field, fixed by `Steps.UnitOf`).
Nothing in Tools/errors/known.lua mentions the field (grep). No Lua error comes from any site below: every one guards nil.

Retail: NOT KNOWN. Tools/engine/api has only forever.txt (no retail dump), no rule names retail for this field. Retail sites
(QuestGlow `ns.isRetail` branch, TRP3) were not run against a retail plate in this search.

Scope searched: `git ls-files` *.lua outside Dev (about 50 sites), plus Dev sites with no fallback. Alias search: no local alias
of the field name found (every hit is the spelled `.namePlateUnitToken`).

## Shipping code: reads ONLY the field (nil on Forever)

| # | file:line | expression | nil does | how often | feature |
|---|---|---|---|---|---|
| 1 | Visions/QuestGlow.lua:443 | `local unit = plate.namePlateUnitToken` in `LockedPlate()` loop over C_NamePlate.GetNamePlates | `if unit and ...` false for every plate: LockedPlate returns nil, silent | Update() while the glow is on and a lock exists (once per Update tick, per plate in the list) | Quest object glow: the lock that keeps the glow on one object for 2 s / 5 yards. Forever: lock never found, falls to `SoftPlate()` path (line 698) so the glow follows whatever soft targeting picks now, and re-locks each tick. Wrong answer, silent. Only if Forever runs the glow at all: not known (gating not read) |
| 2 | Visions/QuestGlow.lua:498 | `local unit = plate and plate.namePlateUnitToken` in `UpdateHiddenSoftPlate()` | `not (unit and ...)` so plate = nil: `hiddenSoftPlate` never set, `ns.SoftPlateHidden(unit)` never asked for it | every Update() (line 683) | Quest glow: hides a dead mob's / unwanted object's soft-targeted plate. Forever: that plate is not hidden by this path. Effects asks `SoftPlateHidden(unit)` itself at Effects.lua:3863/3975/5034 with the unit it has, so the hide may still work there (not checked in this search) |
| 3 | Visions/QuestGlow.lua:509 | `ns.RefreshPlate(changed, changed.namePlateUnitToken)` | passes nil; RefreshPlate (Effects.lua:4176) does `unit or plate.namePlateUnitToken or UnitFrame.unit`, so it recovers | only reached after #2 sets a plate, so never on Forever | no effect |
| 4 | Support/TotalRP3.lua:274 | `local unit = plate and plate.namePlateUnitToken` in a hook on TRP3's UpdateNamePlateSubText | `not unit` returns: TRP3's own Title/Guild lines are NOT hidden while ours show, so both draw | per TRP3 subtext update, per plate | Names, Total RP 3 title/guild ticks (off by default). Forever has TRP3: not known. What `plate` is in TRP3's hook (its own frame or the game's): not known |
| 5 | Visions/EmoteVision.lua:2155 | `local each = plate.namePlateUnitToken` then `type(each)=="string"` | counts 0 friendly players | only inside the "no caster unit" Skip branch, a log line | Emote Vision buff card: debug text "friendly players' N" reads 0 on Forever. Log only, no behavior |
| 6 | Effects.lua:5239 | `targetHidden.plate.namePlateUnitToken or "a plate"` | prints "a plate" | a debug print | /cine debug text only |

## Shipping code: field OR fallback (fine on Forever, listed for completeness)
All other 44 shipping sites read `plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)` (or `unitFrame.unit`):
Effects (about 17), PlateParts (about 16, incl. 1798/1806/1820/1832 which fall to `unitFrame.unit`), HealVisionFrames (4), Frames 6232,
PlateGuild 775, ChatCam 1010, Diagnostics (2), QuestMobs 1093, CombatVision 1476, SpeakerWatch 118, TooltipParts 1436, QuestGlow 562.
ShoulderCam.lua:4779 `name:find("^NamePlate") or to.UnitFrame or to.namePlateUnitToken` is an OR chain with UnitFrame: fine.
PlateParts.lua:370 puts `unitFrame.unit` first. Secret-ness: `UnitFrame.unit` plain 98 of 98 in a dungeon (battleground not known).

## Dev copy only, no fallback (a test can read nil on Forever)
Dev/GatingTest.lua:189 (plate list skipped: `if unit and frame`), Dev/PlateSwitchesPage.lua:219 (Counts: kind nil, counts 0),
Dev/ShelfTest.lua:144 (isTarget nil), Dev/DotNameTest.lua:1300 (`if plate.namePlateUnitToken then`, skipped), Dev/DungeonPlatesTest.lua:608
(log "?"), Dev/NameScaleTest.lua:1513 (compare never true), Dev/DuelTargetTest.lua:53 (log "?"), Dev/SimCalibrateTest.lua:572/586 (falls to "player"),
Dev/SecretProbeTest.lua:306 (the probe itself, intended). Dev copy is not in the player build; cost is wrong test answers, not player cost.
Same lesson as `Steps.UnitOf` (Dev/TestSteps.lua:112): use it.

## Ranking by player cost
No error and no repeated ReportError anywhere (all nil-guarded): no risk of the 5-in-3-s suspension.
1. QuestGlow #1 and #2 (silent wrong answer on Forever, only with Quest Vision's object glow on; Forever use not known).
2. TRP3 #4 (double title/guild lines, only with TRP3 + both ticks on; Forever TRP3 not known).
3. #5, #6 diagnostics only.

## Smallest fix per real bug (NOT built, waiting for the user's OK)
- #1, #2, #3: in QuestGlow.lua use the existing local `UnitOf(plate)` (line 561) in place of the field at 443 and 498, and
  `UnitOf(changed)` at 509. `UnitOf` is defined after `LockedPlate`/`UpdateHiddenSoftPlate`; move it above line 437 (a local function, no cost).
- #4: `plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)`.
- #5, #6: same expression, or leave (log text).
- Dev ones: `ns.TestSteps.UnitOf(plate)`.

Cost: no new calls; the same `or` read once per plate where it already runs. No garbage. No setting changes for existing players
(Forever gets behavior it should already have had: undeclared-change audit card needed under /audit, expected cells: Forever x glow on).

## Proposed test (offline, fails now, passes after)
New Tools/offline/questglowunitof.lua (follow questglowrestmatrix.lua / softtargetheldkit.lua for the stand-in): plates with
`{ UnitFrame = { unit = "nameplate1" } }` and no namePlateUnitToken, `UnitGUID` returning the lock guid:
(a) LockedPlate returns that plate (fails now: nil); (b) UpdateHiddenSoftPlate with a dead soft-targeted unit calls RefreshPlate (fails now: never);
both also with the field set (retail shape) must be unchanged. TRP3: stub TRP3_BlizzardNamePlates, assert the title/guild frames Hide()
when only UnitFrame.unit is set (fails now). Run on forever + retail via many.py; the existing nearlist/teststeps matrices stay as they are.

Not known: whether Forever runs the quest glow / TRP3 in the way the sites need; retail's field; battleground secret-ness of UnitFrame.unit.
