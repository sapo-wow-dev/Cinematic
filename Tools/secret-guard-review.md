# Secret-guard review (2026-12-16): unguarded secrets and weak error handling

Review only. No addon code changed. Sources: Grep site lists, three subagent reads (text+frames, numbers+units,
auras+events; full reports in the session scratchpad), my own error-handling and history passes.
Every "secret when" claim is from an engine rule id or a log, else it is under NOT KNOWN.

## What an escaped error costs (read from Diagnostics.lua, checked)

- `ns.ReportError` (Diagnostics.lua:261) counts the same message: 5 in 3 s (`REPEAT_LIMIT`, `REPEAT_WINDOW`, lines 18-19)
  calls `ns.Suspend`, which stops the WHOLE addon until /reload.
- This holds for errors caught by `ns.Guard` and `Protect` loops too: both call `ReportError` (lines 376, 652) before
  the loop's own counter. So "inside a Guard only that loop dies" is false once the same error repeats 5 times in 3 s:
  the loop dies AND the addon suspends. Errors that repeat slower than that just repeat (error frame, log).
- Uncaught errors in OnEvent handlers and hooks reach the game's handler, which Diagnostics wraps (line 726) and also
  feeds `ReportError`. Same limit.
- So any unguarded secret use that runs per event/per frame is a whole-addon stop, never "one feature".

## Counts per kind (sites read, not all hits; agents read the sites around ~1,000+ grep hits)

| Kind | read | guarded | safe by flow | unguarded | unknown |
|---|---|---|---|---|---|
| 1 Text | ~95 | ~70 | ~17 | 1 (U-T1) | 4 |
| 2 Numbers | ~150 | ~125 | ~15 | 0 clear | 4 |
| 3 Units | ~120 | ~95 | ~15 | 1 cluster (U-E2) | 3 |
| 4 Auras/spells | ~40 | 34 | 4 | 1 (U-A1) | 1 |
| 5 Events/hooks | ~90 | ~60 | ~12 | 13 groups, one rule (U-E1..E3) | 5 |
| 6 Frames | ~70 | ~55 | ~9 | 0 | 4 |

Grep totals (shipped code, 272 files, 307,652 lines): `issecretvalue` 1,165; GetText 243; geometry reads 1,321;
GetAlpha 209; Unit id reads 563; C_UnitAuras 102; RegisterEvent 515; OnEvent handlers 354; hooksecurefunc 295;
HookScript 415; pcall 2,947; `ns.Guard` 102; `ns.Flag` 715.
Coverage limits: auras/events agent read ~90 of ~350 handlers and ~40 of ~295 hooks in full (not read: most of
Camera.lua, ShoulderCam, QuestCam, Atmosphere, QoL, Support bodies, half of Frames.lua's registrations). Own-UI files
(Options, Studio, StylePages, Welcome...) only sampled: their text and geometry are our own frames'.
Helpers: ~110 local Plain/Known/Readable copies read; all ask `issecretvalue` except Style/MirrorTimerStyle.lua:39
(low) and Camera/Camera.lua:1075 (gsub only; see NOT KNOWN). Also: ~50 local copies is against "one name per thing".

## Unguarded (confirmed by reading the code)

### U-A1 Visions/EmoteVision.lua:2258-2263 (UNIT_AURA, player, Buff moment ticked)
`AurasChanged` asks `issecretvalue` for addedAuras and updatedAuraInstanceIDs only. A removal-only change has both nil, so
line 2262 runs `tostring(info.isFullUpdate)`. Rule `forever.unit_aura.payload-secret-in-combat`: isFullUpdate is
secret in fights. The `Fighting()` return (2265) is AFTER it. Verified by me. Runs per player aura change (several/s in
a fight); plain OnEvent, so it reaches the whole-addon limit. Same family as known `buffwatch-secret-update-list` (its
pattern field found this one new hit across all 17 UNIT_AURA files).
Fix: move the Fighting() return above the line, or ask issecretvalue of isFullUpdate and removedAuraInstanceIDs too.
Pin: stand-in secret on isFullUpdate, info with only removedAuraInstanceIDs.

### U-T1 UI/Chat.lua:1631-1645 (GameTooltip Show hook, chat tab or plate tooltip)
`text = fs:GetText()` checked with `type(text) ~= "string"` only, stored in `keep`; the blank-line trim loop (line 1643
today, `while #keep > 1 and not keep[#keep][1]:find("%S")`) indexes it.
**CORRECTION (found building the test, 2026-12-16):** the hook runs `DropTabHint` inside `pcall` (Chat.lua, the
`hooksecurefunc(GameTooltip, "Show", ...)` body), so this error does NOT reach the game's handler and does NOT count
toward the 5-in-3-s stop. It is swallowed and shows only as `/cine debug tiphint` -> "error: UI/Chat.lua:1643: ...";
the effect is that the hint line stays on the tooltip. A silent per-tooltip failure, lower cost than first written
(and the earlier "whole-addon limit" line for U-T1 is wrong). Rule `forever.tooltip.lines-secret-in-instance` (mob tooltips in an
instance); whether a friendly plate or tab tooltip is secret: NOT KNOWN. Per Show over a plate/tab, several/s in a
fight. hooksecurefunc post-hook, no pcall: whole-addon limit. Verified by me.
Fix: `if type(text) ~= "string" or issecretvalue(text) then return end` (the comment already says "left as it is").
Pin: stand-in secret line 2 on a plate tooltip, as typedemotesecret.lua.

### U-E1/E2/E3 Event `unit` argument used with no issecretvalue (rule `retail.events.secret-unit-arg`)
Rule says an event's unit arg can come secret on retail; WHICH events is NOT KNOWN. Core.lua:35 notes even `==` on a
secret name errors. All are unfiltered handlers, use a type check only (not a guard):
- E1 Effects.lua:4469-4507 nearFrame (plate events, UNIT_FACTION, up to ~100/s in a crowd): `unit == "player"`, `nearKinds[unit]`...
- E2 Plates/PlateParts.lua:4682-4697 (UNIT_THREAT_SITUATION_UPDATE/UNIT_TARGET/UNIT_FACTION, all units, many/s in a raid):
  `unit:find`, `SELF_UNITS[unit]`; 4536/4539 `markCheck.units[unit]` on plate add/remove; 5031-5040 healthWatch
  (UNIT_HEALTH family, hottest): `unit:find`. Plates/PlateGuild.lua:870-885 `unit:find`. Known() exists at PlateParts.lua:553, PlateGuild.lua:62.
- E3 Frames.lua:10585 (UNIT_INVENTORY_CHANGED, unfiltered) `unit == "player"`; 10626 (UNIT_PET) `unit ~= "player"`;
  Visions/QuestGlow.lua:1487-1499; Visions/QuestMobs.lua:776-781 (`tokenAnswers[token]`); Visions/HealVisionFrames.lua:1569-1575
  (the same file's 930/1533/1594 are guarded); Visions/EmoteVision.lua:2433 (UNIT_LEVEL).
Fix: one line at the top of each handler (as Effects 2671/2848, HealVisionFrames 930 and CombatTextStyle 2887 already
do), or RegisterUnitEvent(event, "player") where only the player matters (Frames.lua:8114 does). Cost: one C call per event.
Pin: run each handler with `unit = SECRET` (errors on index, compare, key).
Unknown family (pass a possibly secret unit to GetNamePlateForUnit; whether that errors is NOT KNOWN): Effects.lua:1496, 6466;
PlateRowLook.lua:352; PlateSleep.lua:240; PlateCastStyle.lua:2037; AddonSupport.lua:823; NameRowLook 425; PlateHealthStyle 843.

## Unknown (what would settle each)

- Frames.lua:6907-6982 UNIT_SPELLCAST_* for player (only with fadeInOnHostileCast): castGUID STORED (6941, 6951) and compared
  later (6907, 6952, 6967, 6972); `tostring(spellID)` 6958/6964/6979. Own-cast spellID plain on Forever
  (`forever.unit_spellcast_succeeded.plain-spellid`); castGUID: NOT KNOWN. Visions/QuestMobs.lua:705/717 `aimed.id` stored.
  Settle: one fight log of `issecretvalue(castGUID)` on those events.
- UI/Bubbles.lua:657-664 (suspect, verdict UNKNOWN, leaning safe): `said = text:GetText()`, `said ~= state.said`, stored;
  DressCopy 584-598 `text:GetLeft()-inside:GetLeft()` no Readable. Gated by LiftText 689 (Readable top). Safe only if a
  readable top implies readable text and rects: NOT KNOWN. Per frame per bubble. K2 same file 746-754: `state.points[i] = {inside:GetPoint(i)}`
  then `point[5] - by` per frame, unguarded. Settle: bubble trace log with issecretvalue of text, rect, point next to Readable(top) in a dungeon/BG.
  Fix: `issecretvalue(said)` return; Readable(point[4], point[5]) before storing.
- Frames.lua:18101 (user-triggered frame picker): `(width or 0) * (height or 0)` runs BEFORE the issecretvalue(area) test; one click.
- Frames.lua:1703 ReadParts: `count > MAX_PARTS` after pcall, type check only (GetNumRegions/Children of game or other-addon frames; known only for GetNumPoints, ns.NumPoints).
- Visions/RollWindow.lua:457, 846/853/903/980: `drop.reveal[roll.playerName]` table key and tostring sort; ShortName passes a secret
  name through. C_LootHistory names secret in instances: NOT KNOWN. Per roll event.
- Skin.lua:1029 `owner:IsVisible()` bare boolean in an OnUpdate (only that loop + 5-repeat limit); Frames.lua:2396
  `Minimap:GetEffectiveAlpha() < 0.99`; Support/QuestieTracker.lua:148-153, EllesmereUI.lua:556/566/688, DaylightUI 688,
  LeatrixPlus 74 (other addons' geometry, type() check only); Visions/Cards.lua:1583 (menu Test button); Style/MirrorTimerStyle.lua:39.
- Plates/PlateLayout.lua:917 (GetNamePlateSize, type only), Plates/PlateParts.lua:3417 (ns.Reachable only).
- Debug-only (errors a typed /cine debug run, not the addon): bare %.2f/compare of GetAlpha/GetText in Diagnostics.lua
  2211, 2238, 3555, 3601, 3617, 3715; Effects.lua 4616, 4623, 4658, 4710, 4737, 4762; PlateParts 5014, 5173, 5583; RaidStyle 374; MirrorTimerStyle 188; Frames 15300.

Stored-secret check (the f5b6d6be pattern): castGUID pair, Bubbles said/points, Chat keep[] are the open ones. All
others checked are safe (HealVisionFrames member.alpha, Frames baseAlpha/savedRect, PersonalStyle colors, PlateParts alpha).
ManaVision.lua:301 `ManaVisionState().alpha` is secret after the curve; no shipped caller, a test comparing it would fail.

## Error-handling findings (ranked by player cost)

1. Whole-addon stop on any repeating error (above). The sites above are the way in; nothing softens it for a caught error.
2. Silent restore failures, with the state dropped anyway (no log; whether SetCVar can refuse there is NOT KNOWN, the
   code paths use raw `pcall(SetCVar...)` not ns.CVarSet/FightStops):
   - Visions/CombatSoundRules.lua:112-125: `pcall(SetCVar, "Sound_AmbienceVolume", held)` then `ns.db.combatHeldAmbience = nil` regardless; a refused write loses the player's saved volume.
   - Visions/RangeLooks.lua:2913-2918 `ns.RangeLeanOff`: `leanSaved = nil` before three unchecked pcall(SetCVar). (CVars are `test_` ones; known note says none persist in the game's saved files, so cost is a session.)
   - Camera/Camera.lua:646 and Camera/ShoulderCam.lua:5976: pcall(SetCVar) restore, result unread.
   - 21 statement-level `pcall(SetCVar` in all; the framework (ns.LetGoForLogout, FightStops, savedCVars) does this properly, these bypass it.
3. 593 statement-level `pcall(` (no result read): top callees: anonymous functions 65, RegisterEvent/UnregisterEvent ~60 (intended: event may not exist per client), SetFont/SetText/SetStatusBarTexture ~30, SetCVar 21. The tooltip/quest/plate `pcall(function() ... end)` groups
   (UI/TooltipParts.lua 20+, Visions/QuestMobs.lua 5, Plates 10) hide a failure with no log by design for secrets; they cannot be told from a real bug. Only SetCVar ones above can leave state half-changed.
4. Unwrapped OnUpdate: 30 `SetScript("OnUpdate", fn)` not through ns.SetOnUpdate (Core.lua ticker/watch, Director.lua:572/1085, Camera.lua:4315, Options.lua:2001, Slash.lua:1305, UI/Favorites.lua:534, UI/TooltipParts.lua:1752, Visions/CardMoments.lua:719, HealVisionFrames.lua:2611, RangeLooks.lua:3673, Welcome.lua:3319, QoL/Reload.lua:448, Plates/PlateParts.lua:1626, Style/SelfTextStyle.lua:854 HookScript, Frames.lua:11150 ns.Profiled only, UI/PersonalResources.lua:759). Not read one by one whether each is guarded another way (Core.lua ones likely are: not checked). An error there repeats every frame until the 5-in-3 s stop takes the whole addon, instead of a loop breaker.
5. 295 hooksecurefunc and 354 OnEvent handlers: only 102 `ns.Guard`. Hooks/handlers run raw by design; every unguarded secret use above is therefore whole-addon.
6. known.lua gaps: no entry for event unit args used as keys (only the retail recorder one, `recorder-secret-unit-key`, pattern `type(x) ==` ... in Tools/sim); no entry for "removal-only UNIT_AURA payload"; no entry for tooltip line texts type-checked only. Add on fix.

## History check

Patterns searched (my scans, shipped code, own-UI files skipped):
- `local ok, v = pcall(...)` then v compared/indexed within 6 lines: 63 candidates; most guarded by local `Secret()`/`IsSecret()` aliases my regex did not know. Real ones are in Unknown above (Frames.lua:1703; PlateLayout:917). No further hits.
- `type(x) == "string"/"number"` as the only guard, then use: 185 candidates (mostly our own data); the real ones are the event unit args and Chat.lua:1635 above.
- `retail.events.secret-unit-arg`: the pattern is still present in ~14 handlers (U-E1..E3): the 2026-12-01 fix covered only the recorder.
- buffwatch pattern: 1 new hit (U-A1). points-count-secret: ns.NumPoints used everywhere read (2 GetNumPoints calls total, both in guard code).
- B62/f5b6d6be stored-secret: no new store found except castGUID/Bubbles.

## The ratchet (design only; not built)

Prototype measured (scratch scripts, shipped code): "a local assigned from a secret-capable read, then indexed, compared or
used in arithmetic within 8 lines with no guard naming it".
- Raw: 307 number + 114 text + 10 aura candidates; >95% false (our own UI measuring our own frames: Options.lua 65, StylePages 31...).
- With own-UI files skipped and geometry reads dropped (health/power/absorb/alpha, text, unit ids, aura/spell reads only): 55 (number 16, unit 9, text 30, aura ~9 before Plain-in-rhs filter). Read by eye: most are debug printers, our own boxes, nil checks. I did not classify all 55; false-positive rate unmeasured beyond "most".
- Recall is the problem: of the real findings above, the regex catches none (U-A1 is a table field, U-T1 a stored value, U-E handlers use an argument not a read). So a read-then-use regex ratchet would have caught none of B72's siblings.
Proposed instead (two rules, baseline file like stepslint-baseline.txt, counts only go down, runs offline in under a second, no in-game cost):
1. HANDLER rule: in a `function(self, event, unit, ...)` registered for an event, `unit` (or arg2/arg1) used as table key, `==`, `~=`, or `:method` before an `issecretvalue`/Known/Readable call naming it, in the first 10 lines. Today ~14 handlers are the baseline.
2. STORE rule: `x = fs:GetText()` / `GetAlpha()` / hook arg written to a table or upvalue with only a `type(` check on it. Baseline = castGUID, Bubbles, Chat.lua.
Their false-positive rate and recall are NOT measured; first build step is to run them against the 15 findings above and Tools/errors history, report both, then decide.

## Plan, by player impact (each fix its own small step; all "existing players keep settings": none touches a setting)

1. U-A1 EmoteVision AurasChanged (per aura change in a fight; whole addon). Test: new offline stand-in (removal-only info, isFullUpdate = SECRET). Performance: one issecretvalue call per event; no garbage.
2. U-E1/E2/E3 event unit guards (per plate/unit event, hottest: healthWatch, UNIT_THREAT/UNIT_TARGET). Test: one offline script feeding SECRET unit to each handler (extends typedemotesecret.lua). Performance: one C call per event; early return saves the work a secret unit would not have used anyway; RegisterUnitEvent("player") where only the player matters removes calls.
3. U-T1 Chat.lua tooltip hook (per Show). Test: SECRET text line on a plate tooltip. Performance: one call per kept line.
4. Bubbles K1/K2 and castGUID pair: settle with ONE log first (see below), then fix; fix is a Readable check per frame/event.
5. Frames.lua:18101, 1703, RollWindow keys, Skin.lua:1029: tiny, only if the one log shows they can happen (18101 and 1029 are free to do now).
6. CVar restore silent failures (CombatSoundRules, RangeLooks, Camera, ShoulderCam): keep the saved value unless the read-back matches; log "safety". Test: cvarputbackmatrix.lua style with a refusing SetCVar.
7. Ratchet (rules 1 and 2), then known.lua entries (event unit key, removal-only aura payload, tooltip text type-only).
Each fix in its own commit with a fix card (/audit) and a "Performance:" line in the reply.

## Plan v2: grouped by risk (replaces the order above; agreed direction 2026-12-16, nothing built)

Rule for all groups: default is SKIP on a secret (early return, status quo kept, a once-only `safety` log line), never
"proceed with a substitute". Each fix: a fix card (what ran before the failing line, what runs after it today, who
relies on it), an old-vs-new matrix (plain values identical; only the secret case may change, error -> skipped), a
stand-in secret that errors on index, compare (`__eq`, `__lt`), arithmetic, concat and as a key.

### Downstream issues from fixing a guard that was failing silently

A path that errored (or was hidden by a pcall) has never run past the failing line in that state. Fixing it can wake
code nobody has tested. Handled as its own stream, before any fix is written:
1. Classify each fix SKIP (return early, same dead path, no error) or PROCEED (carries on with a value). PROCEED is
   treated as a new feature: its own test, its own group (C), never bundled.
2. Trace card per fix (extends the /audit fix card): what the handler did BEFORE the failing line (partial work a skip
   now drops, or a state left half-set), what runs AFTER it today (nothing, it threw), who relies on the old behavior,
   every state it touches. A skip that drops partial work is declared as a change.
3. Matrix, old code vs new: plain values identical; secret case may only change error -> skipped. Any other
   difference fails and is read before going on.
4. A skip logs once per session under `safety` (a counter, no per-event string), so a feature that goes quiet in a
   dungeon shows in the next log instead of being silent again.
5. Where the failing line also stopped the addon (5 in 3 s), check what the addon now keeps running that used to be
   suspended: features that were off after the suspend stay on. Name them in the card.
6. pcall-hidden sites are left alone unless a log shows a real failure: making them succeed changes features players
   are used to.
7. One fix per commit, so a downstream regression names its cause. The existing offline suite for the touched file
   (Tools/offline, via many.py, 3 at a time) runs before and after; only checks the change can affect, wide sweep at /checkup.

- Group A, secure (skip-only, single known caller, failing line read and verified): U-A1 EmoteVision AurasChanged;
  U-T1 Chat.lua tooltip hook; Frames.lua:18101 (test width/height before multiplying, user-click frame picker);
  the known.lua entries for these. Does not touch the hot paths.
- Group B, skip-only but on an unconfirmed premise or a hot path (do after A, each with a Tools/perf measure and the
  handler's full trace): event `unit` guards U-E1/E2/E3 (Effects nearFrame, PlateParts 4536/4539/4682-4697/5031-5040,
  PlateGuild 870, Frames 10585/10626, QuestGlow 1487, QuestMobs 776, HealVisionFrames 1569, EmoteVision 2433). Premise
  (which events send a secret unit) NOT KNOWN; the cost of a wrong guess is one call per event.
- Group C, changes behavior or drops state (wait for the in-game log, then decide per site; may end as "no fix"):
  Bubbles K1/K2, castGUID pair (Frames 6907-6982, QuestMobs 705/717), RollWindow name keys, CVar restore paths
  (CombatSoundRules, RangeLooks, Camera 646, ShoulderCam 5976), RegisterUnitEvent("player") swaps, Skin.lua:1029
  (ns.Flag turns secret into "hidden"), Frames.lua:1703, other addons' geometry (Questie, Ellesmere, Daylight, Leatrix),
  pcall-hidden sites (left alone unless a log shows a real failure).
- Group C result, plate-unit and secret-name family (2026-12-16, read only, no code changed; full per-site tables:
  side-session-notes/.../groupC/sliceA.md, sliceB.md, sliceC.md; three agents read the code, the sites below were re-read by me):
  Probe facts used: event unit args plain (0 of ~1,700, dungeon, Forever); enemy plate UnitName/UnitGUID secret 226 of 226;
  SENT target name secret 31 of 34; own castGUID/spellID plain; `GetNamePlateForUnit(secret)`, `==`, `:find`, key read/write error.
  Not probed: battleground; UNIT_COMBAT action; `plate.namePlateUnitToken` / `plate.UnitFrame.unit` fields.
  - Sites that take a plate EVENT unit and use it with no secret check (all UNGUARDED; plain in the dungeon, so today they only
    fail if an event arg is ever secret, e.g. a battleground): Core.lua:8392 and Effects.lua:6508 (`memo.unit == unit`, WakeFor, also
    called from Core.lua:7125) and Effects.lua:1496 (markerWatcher), Plates/PlateParts.lua:4705, Plates/PlateSleep.lua:240,
    Plates/PlateRowLook.lua:352, Plates/PlateLayout.lua:1633, Plates/NameRowLook.lua:437, Style/PlateCastStyle.lua:2037,
    Style/PlateHealthStyle.lua:857, AddonSupport.lua:823, Support/DaylightUI.lua:882, Visions/CardMoments.lua:1882 (Spot passes the
    unit to UnitExists/UnitIsPlayer/UnitName/UnitGUID), Visions/HealVisionFrames.lua:1382 (type check only; unit comes from a plate field).
    Ran in the dungeon probe, so cleared for plain args: Core 8392, Effects 6508, PlateParts 4705, PlateSleep 240 (registered unconditionally).
    Cannot tell if they ran (setting dependent): the rest.
  - Visions/QuestMobs.lua ~480-490 `ns.IsQuestMob(unit)`: `tokenAnswers[unit]`, `:find` with no check on `unit`; TooltipParts.lua ~1455
    passes `plate.namePlateUnitToken`. UNGUARDED; enemy plates in the dungeon took this path with 0 errors only if a quest-mob feature was on (not known).
  - Frames.lua:6932/6977/6992/6997 and QuestMobs.lua ~703/716 (`aimed.id = castGUID`, compared later): castGUID compares; only with
    fadeInOnHostileCast / a use-item quest. Own castGUID plain 67 of 67, so no fix is needed on the facts; a skip is insurance only.
  - Atmosphere/LowHealth.lua:2212 `action ~= "WOUND"` on the UNIT_COMBAT action arg, no check, every hit on you; NOT KNOWN if action
    can be secret (amount and max are already guarded). Settled by /cine debug damage (Diagnostics ns.DamageDebug logs it).
  - GUARDED (helpers read, each is `not issecretvalue(v)`): the SENT target name in Frames.lua 6939-6940 and QuestMobs (`Known`), Effects 1222/1239/2671/2848/4472,
    PlateParts 4531-4536, 4689/4701, 5046-5050, PlateGuild 909-913, CombatTextStyle, SpeakerWatch, EmoteVision, CombatVision/Cards name paths
    (not seen with a secret boss name in game), about 145 more by the agents' counts (12 + 60 + 75); about 42 more use a literal token ("player", "target", "mouseover") and cannot be secret.
    UI/TooltipParts.lua:430/729/732 read line text with no check but sit inside pcall (error caught, not reported).
  - NOT KNOWN: whether `plate.namePlateUnitToken` / `plate.UnitFrame.unit` are ever secret (Effects 3830/3856/1827, NameRowLook 384,
    PlateParts 5184 key on them); battleground for every row; UnitStyle.lua:3341/3344 (UNIT_FACTION/PET/DISPLAYPOWER unit arg, type check only,
    not probed); CVAR_UPDATE name `:lower`/`~=` at FollowGame 577, PlateCopy 285, PlateParts 633/1464, UnitStyle 3338, CombatTextStyle 2875 (no evidence it is secret);
    whether fadeInOnHostileCast, Heal Vision plates, a quest-mob feature, Rare spotted card, row looks were ON in the probe runs (decides which sites the probe cleared);
    Effects.lua ns.EnemyNPCRank / Plates/PlateGuild.lua:613 PlateServiceUnit bodies not read.
  - BUILT 2026-12-16 (user OK): skip guards at Core 8392, Effects WakeFor (secret = wakes) and 1496 (secret = every plate), PlateParts 4705, PlateSleep, PlateRowLook,
    PlateLayout, NameRowLook, PlateCastStyle, PlateHealthStyle, AddonSupport, DaylightUI, CardMoments Spot, HealVisionPlateUnit, IsQuestMob; each logs once under `safety`.
    Test: Tools/offline/eventunitsecret.lua section 12 (174 checks forever and retail; 49 failed before the guards). Not built: the LowHealth `action` guard
    (waits for the /cine debug damage answer, user decision), castGUID compares (plain in every probe, no fix needed). DaylightUI has no offline handler test (needs the addon loaded).
  - ANSWERED 2026-12-16 (run q9ee1 `/cine debug hitaction`, Forever, party dungeon, 6 events, 4 in a fight): LowHealth.lua:2212 `action` plain 6 of 6, the compare did not error
    (6 ok), amount secret 6 of 6 (already guarded). No fix on these facts; battleground untested. Rule forever.unit-combat.player-action-plain-in-dungeon.
  - ANSWERED 2026-12-16 (run q6b2f, solo dungeon): plate.UnitFrame.unit plain 98 of 98, plate.namePlateUnitToken NIL 98 of 98, CVAR_UPDATE name plain 5 of 5;
    fadeInOnHostileCast and the Rare card were ON (castGUID plain 62 of 62; plate events 7), plate row looks and Heal Vision plates OFF (not exercised).
    Still not known: UNIT_FACTION/PET/DISPLAYPOWER/LEVEL args (never fired), bubble, friendly nameplate and chat tab tooltips, battleground.
  - Proposed fix shape (not built, waits for the user's OK): one early return per site, `if issecretvalue(unit) then return end` (or the file's own
    Known/Readable; PlateRowLook's Readable is declared after its watcher at 584 and must move up; PlateSleep needs a local), plus a
    `ns.NoteSecretSkip` line. Skip only, no substitute. Test: extend Tools/offline/eventunitsecret.lua (secretstandin.lua) with a handler
    per site fed a secret unit: no error, issecretvalue called first, plain results identical; matrix CELL lines through the audit kit for the plain case.
  - PLATE NAME / GUID VALUES (2026-12-16, read only, no code changed; three agents read the code, reports in
    side-session-notes/.../plateName/sliceA.md, sliceB.md, sliceC.md; I re-read the findings below myself). Scope: a name or GUID
    STRING read from a plate's unit (UnitName, UnitGUID, plate name text, ns.UnitNameKey/NameKey) used where a secret errors
    (key, == ~= <, :find :match :lower #, UnitExists/UnitIsPlayer/GetNamePlateForUnit(secret)). Checked facts used: dungeon enemy
    name/GUID secret 226 of 226, friendly plain 12 of 12; Warsong Gulch out of a fight: friendly plain 753 / SECRET 124 of 877,
    enemy name plain 11 / secret 7, enemy GUID secret 18 of 18 (run q0628, rule forever.plate.names-in-battleground); on a
    secret string tostring/../format RESULTS are secret too (rule line 1553), so `tostring(secret):find` errors.
    RESULT: UNGUARDED 0 sites that run per plate, per frame or per event. About 163 sites read in full by the agents (A about 48, B about 45,
    C about 70; C also grep-classified about 25 literal-token reads); guarded or safe by design: A 46, B 33 + 7, C about 52.
    Every guard helper's body was read and is `not issecretvalue(v)` (B: Known, Ask, Plain, Readable, Answer; A: ns.NameKey /
    ns.UnitNameKey Core.lua:35-48, Known Effects.lua:1552, Plain Frames.lua:5996/6907, RuleAxes.lua:23; C: Plain, Clean, Known, NameOf,
    GUIDOf, PlainGuid, NpcGuid, Readable, Secret, Text, WhoOf). Name-keyed tables (PlateGuild questie[name] 328/553, allyOf[guid],
    answers[guid], spent[guid], met, stalk, levels, raresSeen, glow.givers, targetNames, byName/duels.ended) are written and read
    only after such a gate; QuestMobs falls back to tokenAnswers keyed by unit token when the GUID is secret. The duel scan
    (Effects.lua:2439-2458, the one place that works on FRIENDLY plates by name) takes `ns.UnitNameKey(unit)` (nil when secret) and
    falls back to a plate-keyed pair, so the Warsong secret-friend case is handled. Plate name TEXT is only passed to SetText,
    GetStringWidth, GetTextColor, SetAlpha, tostring or a boolean test, never compared or keyed (PlateParts 836 asks first; 5377 prints
    "(secret)"). PlateParts.lua:2295 Measure() re-read by me: pcall + `Known(a)` on the number, then arithmetic: guarded.
    Sites left, ranked by player cost (none is per frame or per plate; none can reach the 5-in-3-s stop; none runs in the dungeon or
    Warsong probes as a proven error):
    1. Visions/CardMoments.lua:1902-1905 (NOT KNOWN, COMBAT_LOG_EVENT_UNFILTERED, only while the Kill streak card is on): `sub == "PARTY_KILL"
       and source == UnitGUID("player") and type(dest) == "string" and dest:find(...)` with no issecretvalue. These are combat-log
       fields, not plate values; whether they arrive secret is NOT KNOWN (no probe). Runs per combat-log event (hundreds/s in a fight),
       in a plain OnEvent, so IF secret it errors every event and suspends the addon: highest cost IF the premise holds. Fix: after the
       CLEU read, `if issecretvalue(sub) or issecretvalue(source) or issecretvalue(dest) then return end`. Applies to friend and enemy.
    2. UI/TooltipParts.lua:377 and 652 (pcall-hidden): `tostring(UnitGUID(unit)):find("^Player%-")` reached only when
       `ns.Flag(UnitIsPlayer(unit))` is false. A secret GUID makes tostring's result secret, so find errors inside pcall (577, 651):
       isPlayer reads false, no report. Per tooltip over a plate/unit. Not an addon stop. Fix if wanted: `local g = UnitGUID(unit);
       if issecretvalue(g) then return false end` before the find (changes nothing but the swallowed error).
    3. Effects.lua:7133-7134 ShowsQuestObjective (pcall-hidden): `titles[text]` with tooltip line text as key, no issecretvalue.
       A secret line fails the pcall, answer becomes "no". Tooltip text, not a plate name. Fix: `and not issecretvalue(text)` first.
    4. Camera/ShoulderCam.lua:1379 (`g:match` on UnitGUID("npc")), Camera/Camera.lua:1678 (`guid == UnitGUID("player")`), QoL/MarkerWheel.lua:868
       (SetText of UnitName, a secret is fine there): pcall-hidden by design, left alone (Plan v2 rule 6).
    5. Visions/CombatVision.lua:1445 `BossCard({name = (UnitName(unit))})`: a possibly secret enemy plate name goes into a card;
       Cards.lua:1050 Beside() guards the dedupe compare (`plain = not issecretvalue(name)`); other card renderers NOT read. NOT KNOWN.
    6. Support/TotalRP3.lua:68/120: our side asks Known(id) first; whether TRP3's own getUnitID handles a secret name is NOT KNOWN
       (our pcall swallows it). Plates/PlateCastStyle.lua:1618 SetText of a possibly secret GetText outside a pcall: SetText takes a secret; fine.
    7. Perf note, not an error: Frames.lua:4810-4817 mouseover state: with a secret GUID (instances) the unchanged-state early return
       never fires, so the state is recomputed on each ask.
    WHAT THE PROBES CLEAR: only that the 14 plate guards (c78625d6) and the sites above logged 0 errors in the dungeon (enemy secret, friend
    plain) and Warsong Gulch out of a fight (friend secret 124, enemy secret 7/18). A site is cleared only if it ran with a secret there:
    PlateGuild (guild rows) and plate row looks were OFF in q0628, so the guild/name-keyed paths are cleared by reading, not by the probe;
    fadeInOnHostileCast and the Rare card were ON. The duel scan needs a duel: not seen. 0 in a fight in the battleground.
    NOT KNOWN LIST (plate-name family): any secret name or GUID IN A FIGHT in a battleground; whether CLEU fields (item 1) can be secret;
    whether the friendly plate or chat tab tooltip lines are secret; TRP3's own handling; the other card renderers (item 5).
    TESTS PROPOSED (only for what could be built; nothing to guard for the 0 unguarded): extend Tools/offline/eventunitsecret.lua with
    Tools/offline/secretstandin.lua: (a) CardMoments CLEU handler fed `sub`, `source`, `dest` each SECRET, Kill streak on: no error,
    issecretvalue asked first, plain PARTY_KILL still calls Killed with the same name; CELL lines `client=%s handler=13-cardmoments-cleu event=CLEU
    unit=secret|plain`; (b) TooltipParts IsPlayerUnit with UnitGUID returning SECRET: returns false, no pcall needed, plain GUID "Player-..." true
    as before; (c) ShowsQuestObjective with a SECRET tooltip line: false, no error, plain identical. Impact on existing players: none
    (a secret case only changes error or swallowed-error to skipped; no setting, no saved variable). Performance, per fix: (a) one
    issecretvalue call per combat-log event (up to a few hundred/s in a fight, no garbage; saves the work after it when secret); (b) one
    call per tooltip; (c) one call per tooltip line scanned. Not built; waits for the user's OK on items 1-3.
- Group D, tooling (no game behavior): ratchet rules 1 and 2, built only after measuring false positives and recall.
  - BUILT 2026-12-16 (d4a01e5d): Tools/offline/secretlint.py + secretlint-baseline.txt, measured in Tools/audits/2026-12-16-secret-ratchet.md.
    Handler rule: 8 of the 11 Group B handlers found on the old code; misses the far use (past 40 lines), an alias (`token = unit`) and a named function.
    Store rule: a pattern guard, recall not measured on a known finding. Baseline went 5 -> 3 (c5f7ac87 guarded CooldownRing and Tracking) -> 2 (34d82120 SelfTextStyle);
    the 2 left are QoL/WheelsPage.lua EditBox text (false positives, never secret).
  - Wired into Tools/hooks/pre-commit (check secretlint, with stepslint) so a rise in the count refuses the commit; `--selftest` has 10 cases (7 handler, 3 store).
  - Not built: the "15 known findings" and "50 guarded sites" tests below (the card's measured recall stands in); recall for aliases and named handlers.

## Tests (written first; each must FAIL on the current code, then pass after the fix)

Stand-in secret (one shared helper, the next step after typedemotesecret.lua's, put in Tools/offline so tests stop
making their own): a table whose `__index`, `__tostring`, `__concat`, `__add/__sub/__mul/__div`, `__lt`, `__le`, `__len`
all error as the game's; `issecretvalue` returns true only for it; used as a table KEY it is caught by a wrapped
`rawset`-proxy table that errors on a secret key. Limit, written in each test header: plain Lua 5.1 cannot make
`==`/`~=` against a string, number or nil error (`__eq` fires only between two tables), so a test cannot prove an `==`
guard. For `==` sites the test asserts instead that the guard (`issecretvalue(unit)`) is called before the compare
(tripwire: `issecretvalue` records its calls; the handler must call it with the stand-in before touching it). Real `==`
behavior stays an in-game question (below).

Group A (build, then run before fixing to see FAIL, after to see PASS), each a new check in an existing script where one fits:
| Test | Where | Feeds | Must show |
|---|---|---|---|
| A1 removal-only aura | new `emotevisionaurasecret.lua` (loads Emote Vision, Buff moment on) | UNIT_AURA info `{ isFullUpdate = SECRET, removedAuraInstanceIDs = {1} }` (added/updated nil), then a normal full and added update, in and out of `Fighting()` | old: error at 2262; new: no error, `auraSeen.last` set, plain updates give the SAME `auraSeen.last` text as before |
| A2 tooltip hook | extend `typedemotesecret.lua`'s loader or a sibling `chattooltipsecret.lua` | plate and tab tooltip with line 2 text SECRET, then all-plain lines with a trailing blank spacer | old: error at 1640; new: no error, tooltip left as is, plain case removes the hint line exactly as before (same lines out) |
| A3 frame picker | check beside the `Frames.lua:18101` code (`framepicksecret.lua`) | a frame whose GetWidth/GetHeight return SECRET, and a plain one | old: error at the multiply; new: skipped; plain pick returns the same frame |
Each also asserts: the skip logged once under `safety` (call it 3 times, one line, a counter), and the matrix rule (plain
inputs identical old vs new, run against `git show HEAD:` copies through the audit kit, Tools/offline/matrix.lua).
Reuse checked first: `secretease.lua`, `bufffadesecret.lua`, `secretappliedtest.lua`, `rangeplatesecretmatrix.lua` cover
other sites (stand-ins are per file, so the shared helper replaces the copies one test at a time, only when touched).
Prerelease: one `Smoke()` per fixed bug in `Tools/prerelease.py` (A1 to A3 get a line each); known.lua entries
(`removal-only-aura-payload`, `tooltip-text-type-only`, `event-unit-key-secret`) each with its `example` and `pattern`,
then `python -I Tools/errors/errors.py selftest`.
Checks run only through `many.py` (3 at a time); plus `luacheck` (baseline clean) and `stepslint.py`.

Group B (per handler, before the fix): one script `eventunitsecret.lua` calls every listed handler with `unit = SECRET`
plus plain units, `nameplate1`, `player`, nil; asserts no error, `issecretvalue` called with the stand-in first, plain
results identical to old code; run on forever and retail (`many.py --clients`). Perf: Tools/perf on a recorded crowd for
`PlateParts` healthWatch and UNIT_TARGET/THREAT, ms before and after, reported in the commit reply.

Group C: no test is written until the in-game run answers whether the secret case exists; each site that stays gets a
test of the same shape, each that is dropped gets a line in "NOT KNOWN" closed. CVar restore paths: a refusing
`SetCVar` stub through `cvarputbackmatrix.lua`'s harness (saved value kept when the read-back differs).

Group D (ratchet): tests for the ratchet itself: it must flag the 15 known findings (recall), flag none of a clean
sample of 50 guarded sites (false positives), and fail on a new unguarded handler line added to a temp copy.

In game (one run, needs your OK first): see below. Tests there are `ns.TestKit.Define` kit tests, gamepad flag set, CineMode on, a
self-running `/cine debug` step, result read from the log with each deverror/BLOCKED line listed with its owner.

## One in-game run that would settle most unknowns (not run; needs your OK)

A /cine debug that, in a dungeon and a battleground with a few mobs and friendly plates, logs per event `issecretvalue` of: the unit arg of NAME_PLATE_UNIT_ADDED/REMOVED, UNIT_FACTION, UNIT_THREAT_SITUATION_UPDATE, UNIT_TARGET, UNIT_HEALTH, UNIT_INVENTORY_CHANGED, UNIT_PET, UNIT_LEVEL; castGUID on player UNIT_SPELLCAST_*; a friendly plate tooltip's GetText; a bubble's GetText/GetLeft/GetPoint next to Readable(top); C_LootHistory names; and whether `GetNamePlateForUnit(secret)` and `secret:find` error. Check on disk first: Forever client, Dev build loaded, plates on, CineMode on.

## NOT KNOWN

- Which events send a secret unit (retail) and whether plate tokens ever do.
- Whether `unit:find`, `GetNamePlateForUnit(secret)`, or `secret == nil` / `~= nil` error (the agents treated nil compares as allowed per an engine rule on GetRaidTargetIndex only).
- Whether a friendly plate's or chat tab's tooltip lines are secret; whether battlegrounds do what instances do.
- Whether bubble text, rects, GetPoint, other addons' geometry, camera zoom (~80 arithmetic sites) or map position values are ever secret.
- Whether SetCVar can refuse in the restore paths in item 2.
- Whether the 30 unwrapped OnUpdate sites are guarded another way (not read one by one).
- Why the chat edit box text became secret in B72.
