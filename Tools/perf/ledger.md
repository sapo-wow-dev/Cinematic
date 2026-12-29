# Performance ledger

Every fix from the /perf skill: what, expected saving, commit, measured
result after the next recording. Older history (2026-10-30 to 2026-11-19) is
in the cpu-profiling memory; its leads still open are copied below.

Recordings: `python Tools/perf/analyze.py --all` keeps each one in
Tools/perf/history/ (local, not committed) and writes a report to
Tools/perf/reports/.

## Baselines

| Date | Client | Kind | Real ms/frame | KB/s | Over 5 ms |
|------|--------|------|---------------|------|-----------|
| 2026-11-19 07:14 | forever | CineMode, calm, solo, 40 plates | 1.232 | 120 | 1.2% |
| 2026-11-22 01:40 | forever | CineMode, calm, solo, 5 plates | 0.416 | 24 | 0.9% |

## Fixes

| Date | Issue | Change | Expected | Commit | Measured |
|------|-------|--------|----------|--------|----------|
| 2026-11-22 | 1. FriendRowWanted full settings scan x6 / 10 s | Row column keys listed once (ns.plates.FriendRowsTicked), relisted on a new key (ns.db __newindex); test friendrows.lua: same answers on the real 8,322-key settings, 19x faster offline | the 6-9 ms UpdatePlates spike every 10 s gone | - | 02:28: UpdatePlates worst 9.01 -> 2.11 ms in 120 s. Confirmed |
| 2026-11-22 | 2. Combat list kept 2 s | 10 s while ns.SlowChecks (SHOWN_STEADY_SLOW); test combatshownhold.lua | ~0.7 ms off most frames passes (3.3 -> ~2.6) | - | 02:28: GetCombatShownFrames 0.82 -> 0.56 ms a pass, UpdateFrames 3.30 -> 3.15. Partial: still worked out on most passes (an input it compares changes: likely the rule facts stamp while moving, 20% of frames) |
| 2026-11-22 | 3. Idle tick held busy by every wake | Only idleTick.HARD_WAKE holds Settle(); "tick busy: why" counts in recordings; test idletick.lua | ~0.085 ms a frame calm in CineMode (26 -> ~10 ticks/s) | - | 02:28: no change (24 ticks/s): a shown GameTooltip held the full pace on 56% of frames, moving 20%. The wakes it covers now under 3%. Blocked by the tooltip hold |
| 2026-11-22 | 0. Favorites page left shown with no parent: "settings open" from login (ns.OurSettingsShown), so ns.SlowChecks off all session till the window was opened once | canvas:Hide() before RegisterSubpage (UI/Favorites.lua) + WatchSettingsCanvas skips parentless canvases (Options.lua); test settingsclosed.lua | every idle saving back from login | - | 02:28: slow checks on 92% (was 2.4%). Confirmed. Found by the 02:20 recording: slow checks off 97.6% "settings open", 0.79 ms/frame |
| 2026-11-22 | 5. A shown GameTooltip held the tick's full pace (56% of frames in a city), blocking fix 3 | Held only while the Tooltips page handles tooltips (idleTick.TooltipHolds + ns.TooltipsHandled; its ns.UpdateTooltip is the only tick step reading it); test idletick.lua (tooltip cases) | fix 3's saving: ~24 -> ~10-14 ticks/s standing still (moving still holds it, 20%) | - | 13:33 (open world): no "tooltip shown" busy reason left. Holds now: fight 48%, settling after PLAYER_TARGET_CHANGED 39% (expected) |
| 2026-11-22 | 6. Calm Timer worked the fight frames list's rows out on every pass (4-6 ms, 8/s; 10 of 12 slow calls in the 13:33 fight run) | tickTables.fightTicks kept while `fighting` (fight or Calm Timer), made afresh once at PLAYER_REGEN_ENABLED, which now also stamps lastCombatAt (Frames.lua); test combatshownhold.lua: 298 rows -> 0 a Calm Timer pass | the 9-13 ms Calm Timer hitches down to ~5-8 ms (the list's ~4 ms gone; the rest is UpdateFrames' hidden 6 ms) | - | 14:11 (fights 79%): rows worked out down 85-92% (IsCineShowOn 4.13 -> 0.63/frame, IsCombatShowOn 3.21 -> 0.25), but GetCombatShownFrames 0.42 -> 0.46 ms a call, worst 6.3 -> 10.5. **No time saved**: the rows' ticks were not its cost. Kept (harmless, fewer calls) |
| 2026-11-22 | 7. Quest walk (Show just that quest) walked the game's whole tracker every frames pass, ~0.8 ms, settled walks changing nothing | Walk only while the others fade, the tracker's own alpha changes, 2 s after a quest log/watch/zone/scenario change or a reveal (focus.watch, Focus), a timer / Close the gaps / others up, and once a second else; skipped passes reuse the last walk's answers (Frames.lua QuestFocusTick); test questwalkskip.lua; bench questwalk now settled with questRevealTime 60 | ~0.8 ms off each frames pass while a quest is shown alone (1.55 -> ~0.8 ms in the bench) | - | 15:31 perf: walked 47 of 47 passes, no gain: Close the gaps (questRevealCollapse, on for the user) kept every pass walking. Now its copies stay as drawn between walks too; walk reasons counted ("quest focus: walked for ..."); the perf test fails if settled passes don't mostly skip. **15:40 perf: quest walk 1.071 -> 0.035 ms a call (-97%); held 10 s it walked 10 of 56 passes (3 tracker changes, 7 once a second), the game putting back 0 of 200 parts. Confirmed.** |
| 2026-11-23 | 8. Friendly rows' key list relisted (~8,300 keys, 3.8 ms) on the first plates pass out of every fight: the fight sound cue adds combatHeldAmbience, and ANY new key marked the list stale | Only a new plate.../name... key marks it (Effects.lua NewKey); test friendrows.lua (+4 checks: a cue's key 3 times, another new key: list kept; new name/plate keys: relisted and seen) | ~3.8 ms off the slow frame at each fight's end (6 in the 17:10 run) | - | 17:57 normal run (fixes 8-10 loaded, 17:41 reload): UpdatePlates worst 1.43 ms, UpdateCVars 3.89 (the name sets, lead 1). Only ONE fight end in it: likely, not confirmed |
| 2026-11-23 | 9. Plates pass never quiet in the Calm Timer with a kind ticked for fights (~27 full passes a second, ~0.23 ms a frame deep) | Kinds held at 0 after a fight count as settled like a fight's; SameAsBefore has the Calm Timer in its inputs (its end brings a pass at once); card 2026-11-23-calm-plates-settle.md, test calmplatesmatrix.lua | ~0.08-0.15 ms a frame real in Calm Timers | - | - |
| 2026-11-23 | 10. Target of target's frame dressed whole twice a frame (its OnUpdate resets the power bar's fill and color; ~38 StyleLook a frame) | A game set on a bar with nothing of ours dresses the frame once 0.2 s later (at once for a new unit, a green mana color, or a bar with ours); card 2026-11-23-tot-redress.md, test totredressmatrix.lua | est. 0.06-0.15 ms a frame real while a ToT shows (~0.48 deep) | - | Not measurable in a normal run (DressFrame untimed). Limit: an enemy ToT's name is secret in Forever fights (secrets-combat rule): then still dressed at once, no saving |
| 2026-11-23 | 11. Plate parts keeper put back every faded part of every plate each frame (~17 a plate; 0.134 ms a frame at 15 plates, 18:34 deep run), gone plates' parts too (old leads 5, 4) | Only parts the game fades itself polled each frame: threat glows (animations), the cast bar where there's no CastBarsContainer (the game fades the bar inside, read in the Forever source); the rest swept every 0.5 s ("plate parts: put back by the sweep" counts any the game did set); a removed plate lets go (Plates/PlateParts.lua); test platekeeper.lua | ~0.10-0.11 ms a frame at 15 plates (60 of 135 parts a frame offline); more after a long session | - | - |
| 2026-11-23 | 12. Camera speed writes: ns.SetHeldSpeed 0.76 ms a call (the game's XP bar redraws on every CVAR_UPDATE, our bar hooks after), ~7/s in the Chat Cam's drift | Speed step 2% -> 5% in ChatCam, QuestCam, ShowMe, the fly-by (as CameraScripts); test speedwrites.lua (slow drift 220 -> 100 writes, a quick swing 122 -> 89) | ~0.03-0.04 ms a frame while the Chat Cam drifts; less on quick swings | - | - |
| 2026-11-23 | 13. Shoulder Cam FormNow made a closure per read (~100/s with the cam on) | One ReadForm function (Camera/ShoulderCam.lua); test shoulderformread.lua: 0.09 KB per 1000 reads | ~6.6 KB/s with the Shoulder Cam on | - | - |
| 2026-11-23 | 14. ns.FindCameraScript made every built-in camera script to find one (~220 KB a look) | Makes only the one asked for (Camera/CameraScripts.lua BuiltinScript); test findcamerascript.lua: same script as the list's for every id, 0 KB a look (the list 230 KB) | the 220 KB garbage bursts per camera start / script page look; lowers the floating memory figure | - | - |
| 2026-11-23 | 15. Visual Effects rows asked every tick in CineMode (the cinematic bypass); 4 -> 10 effects on 11-23 (inn, haze, frost, rainlens, lightning, density): ns.RowOnNow from the tick 0.2 -> 6.4 a frame, with RuleFacts ~0.18 ms a frame (18:53 deep run) | Every EFFECT_ASK (0.1 s) in CineMode too, at once on a fight start/end, CineMode on/off, the effects demo and its end (Core.lua effectAsk.Due); test effectask.lua: 20 asks in 2 s at 80 fps (was 160) | most of ~0.18 ms a frame deep while the tick runs at full pace (moving, tooltip, fading) | - | - |
| 2026-11-23 | 16. Centered Cooldown Manager bars: PlaceBar made two closures (Goal, FadedGoal) per bar per pass, ~0.7 KB a bar; 10 passes a second in fights (utility = "recharge" keeps `any` on), up to 3 bars: ~21 KB/s (19:47 normal fight run, UpdateReadyOnly 20.8 KB/s) | Made once on shownIn (Frames.lua is at 200 locals), the bar's numbers in shownIn.placing; test centerbar.lua: 528 bar layouts, every goal the same as the old code (kept in the test), 1000 bars 0 KB (old 703 KB) | ~14-21 KB/s in fights | - | - |
| 2026-11-23 | 17. Vitals drew every layer every frame with secret health (fights on Forever: it can't sleep, can't tell full from low), "Vitals: apply" 0.092 ms a frame at 113 fps | Drawn every SECRET_DRAW (1/40 s) then, at once on a hit, a flash, a test or the quick look; Apply's motion goes by GetTime, so it moves as fast (Atmosphere/LowHealth.lua); test vitalsdraw.lua: 40 draws a second secret, 120 plain, a hit drawn the frame it lands | ~0.06 ms a frame in fights at 113 fps | - | - |
| 2026-11-23 | 18. Timers on 11-23's untimed code ("not wrapped" 0.39-0.56 ms) | "Unit frame dress" + "Unit power keep" (Style/UnitStyle.lua, the best suspect), "Cooldown Missing pass"/"show", "Drain ring watcher", "Plate mouseover watch", "Mana Vision events", "Feature loop gates" (Profiler.lua wraps ns.SyncFeatureLoops), "Detached parts walk"; Chat's copy watch set once till cleared (was per chat line); test newtimers.lua | names the untimed cost in the next normal run | - | - |
| 2026-11-22 | 4. FindQuestieIcon closure + table per plate | Children as varargs (PickQuestieIcon); test questieicon.lua: 0 KB per 1000 looks | ~14 KB/s at 40 plates, with Questie loaded only (the sweep is gated on QuestieLoader; never ran without it) | - | - |
| 2026-11-30 | Audit A1. Analyzer traced 19 of 107 rows to another file's function of the same name, first in disk order ("Vitals" -> Effects.lua) | A label's passed function looked up in the label's own file (nearest above), ns.X where defined, the rest sorted; card 2026-11-30-perf-label-sources.md, check analyze.py --selftest (source_check) | Source: lines right for every row | - | - |
| 2026-11-30 | Audit A2+A9. Deep runs: a row's net took off only its own wrappers (a section with 400 wrapped calls under it read ~2x), and the not-timed gap took off every wrapper (hid untimed code) | Profiler.lua counts each row's nested wrapped calls and the in-row part of a wrapper (overheadIn); analyze.py net_ms / untimed_gap; card 2026-11-30-perf-wrapper-cost.md, test Tools/perf/wrappertest.py (synthetic run: rows within 10% of the truth, was +90% / -100%) | deep rows and the gap readable as real ms | - | 11-23 18:53 deep run re-read: Update tick 0.845 -> 0.514 net; not timed hidden -> 0.312 |
| 2026-11-30 | Audit A3. The started-soon-after-login warning measured from /cine profiler stop, or missed page-button runs | Profiler.lua saves sinceLogin with the recording; analyze.py reads it first (old ones: the log, stop left out); card 2026-11-30-perf-since-login.md, check analyze.py --selftest (login_check) | the warning on every early run | - | - |
| 2026-11-30 | Audit A4-A6. Regressions matched by name across sections; slow-call hidden time guessed every part sat under the biggest (siblings taken off, section's own never named); a section with parts never flagged for garbage | Regressions by (section, name); the recorder keeps each part's start/end and writes each one's own time ("; own:") in slow-call lines; a section's own KB; card 2026-11-30-perf-analyze-rows.md, tests profilerslowmatrix.lua, analyze.py --selftest (analyze_check) | hidden time named where it is | - | - |
| 2026-11-30 | Audit A7. Older fight recordings were kind "fight", newer "fights": never compared; coverage's many plates at 16+, kinds at 21+ | fights_of / plates_of shared by kind_of and coverage; card 2026-11-30-perf-recording-kinds.md, check analyze.py --selftest (kind_check) | fight runs compared across 2026-11-22 | - | - |
| 2026-11-30 | Audit A8. --bench compared runs made at any build, CineMode, plate or faded-frame count | Compared with the latest like run; else marked "not like for like" with no verdict; card 2026-11-30-perf-bench-like.md, check analyze.py --selftest (bench_check) | bench verdicts only on like runs | - | - |
| 2026-11-30 | Audit B2. A section that errored kept `current` till the frame's end: later sections that frame filed as its parts, out of the frame's time | While profiling, a main-thread section runs through pcall: its time recorded, error passed on unchanged; calibration times parts inside a section; card 2026-11-30-perf-errored-section.md, test profilererrormatrix.lua | worst/spike counts right in frames with an error | - | - |
| 2026-11-30 | Audit B3. A step handed to Core's Step already wrapped was recorded twice: two rows in deep runs (X, ns.X), one row doubled in normal runs (SetEntryAlpha: ms and calls x2) | ProfileStep leaves wrapped functions to their wrapper; card 2026-11-30-perf-step-once.md, test profilerstepmatrix.lua | SetEntryAlpha's row halves (the real figure) | - | - |
| 2026-11-30 | Audit D. A label set off again inside itself listed itself as its own part ("Unit power keep": KeepColor -> fill hook -> Keep) or counted twice in its row | A call of a label already running is untimed (in the outer's time); card 2026-11-30-perf-self-nested.md, test profilerselfmatrix.lua | Unit power keep read once | - | - |
| 2026-11-30 | Audit C1 + D. Timers on the wrong call: Unit frame dress missed RefreshUnitStyle's passes; Combat text named three handlers; Drain ring watcher timed every frame, not its event looks; the first detached walk in SetEntryAlpha's row; feature loop wakes untimed | DressFrame timed; new Unit health color, Unit portrait dress, Unit frame game set; Combat text: totem casts / your hits / target hits; each ring Update timed; the inline walk timed; every gate run timed; card 2026-11-30-perf-timer-places.md, test newtimers.lua | names the untimed unit-frame and wake cost in the next normal run | - | - |
| 2026-11-30 | Audit D. SetCVar forwards to C_CVar.SetCVar (Forever source), both hooked: every SetCVar write checked twice (held settings, plate addon rows) and counted twice | SetCVar's hook skips the write its C_CVar hook just checked (same setting, same frame); card 2026-11-30-cvar-hook-once.md, test cvarhookmatrix.lua | half the hook work per SetCVar write (~7/s in the Chat Cam's drift) | - | - |
| 2026-11-30 | Audit C2-C9. Hot loops, events and hooks untimed (camera script watcher, Shoulder Cam poller/follower, cooldown stacks/keybinds/numbers, unit frame parts, raid frame dress, plate parts easer/When/mouseover/events, camera speed watch, director guard, personal mana, card moments, Heal Vision, FadeDetached hooks) | 25 new labels (card 2026-11-30-perf-hot-timers.md), test newtimers.lua | "not timed" named in the next normal run | - | - |
| 2026-11-30 | My A5 fix took every ns.ProfileAdd part as ending when reported: Frames.lua reports its pass's parts in a batch at the end, so combat list and GetCombatShownFrames (one 5.8 ms stretch) each claimed ~2.4 ms own (11:02 deep run) | ns.ProfileAdd takes the stretch's start; Frames.lua passes it for 18 parts; a part without one (a sum) holds nothing and has no own figure; card 2026-11-30-perf-batched-parts.md, test profilerslowmatrix.lua | slow-call own times right in the frames pass | - | - |
| 2026-11-30 | 19. Shoulder Cam follower: ~7.3 KB of tables a frame (273 KB/s normal city run, 72% of the addon's; 692 KB/s deep), 0.20 ms a frame, every frame with Frames follow you on | Point reads without new tables (HasPoints; ReadPoints into the entry's own; a riding frame kept while home; placement reads back into its last); card 2026-11-30-shoulder-follow-garbage.md, test shoulderfollowmatrix.lua (24 states: same placements, garbage 812-1844 -> 0 KB per 1000 ticks); bench /cine debug perf shoulderfollow | ~270-690 KB/s less garbage; some of the 0.20 ms | 4bcb490 | 12:21 bench (/cine debug perf shoulderfollow, Forever, CineMode, standing): 0.01 KB a call (was ~7.3: about 0 KB/s, was 273-692). Time 0.211 ms a call, unchanged: the anchor reads and walks, still every frame |
| 2026-11-30 | 20. The log's trim made a new 5000-line table every 50 lines with verbose logging (dev copy, /cine verbose): ~2.4 KB a line logged, charged to whatever logged ("Personal mana cost events" 19 KB/s in the 13:11 run) | Trimmed in place (Diagnostics.lua ns.Log); test logtrim.lua: verbose 2.54 -> 0.11 KB a line, plain 0.42 -> 0.11, same lines kept | dev recordings' garbage reads true; ~19 KB/s less there | - | - |
| 2026-11-30 | 21. Enemies in yd fade read your whole spellbook and bars every 3 s for its range rings (Frames.lua LookForRings): ~11 KB/s of the game's spell tables with Nearby Enemies on (13:11 run) | Read again on spell, bar, form and talent events, else once a minute; test platedistance.lua: 9 reads in 30 s -> 0, a changed range used after its event | ~11 KB/s (an estimate: offline stubs make no game tables) | - | - |
| 2026-11-30 | 22. Detached parts walk: each frame's children and regions copied into two new tables, ~36 KB and 2.2 ms a walk, at each managed frame's fade out (13:11 run) | Gone over as the game hands them back; the root's list, seen set and count reused (FadeDetached.lua Walk, WalkRoot); test detachedwalk.lua: 63.2 -> 0.78 KB a walk offline (100-button row + 5-deep chain), the same parts taken, time the same | ~36 KB less per walk; the 2.2 ms mostly stays (skipping unchanged roots: not done, a part made later by an XML template could be missed) | - | - |
| 2026-11-30 | 23. Drain ring watcher: 4.1 KB and 0.51 ms a look (~4 a second, 13:11 run): Paint built its 15-key list and parts table, IconSpells a new table twice an icon, Charges 4 closures, every look | Made once / reused (UI/CooldownRing.lua); test cdmring.lua (+1): 1.06 -> 0.31 KB a look offline (one ring) | ~2-3 KB a look; the rest not explained (the digs' sums cover ~1.5 of 4.1) | b0d5f09 | 13:51 bench (/cine debug perf ringlook, Forever, Duskwood, CineMode): 0.98 KB a look (4.13 in the 13:11 recording), 0.47 ms a look (0.51): the garbage cut, the time not |
| 2026-12-03 | 25. Cooldown Manager icon walk (EachCooldownIcon, all) made a new iterator closure each walk: on Forever the bars' pools are the game's secure pool behind a proxy, whose EnumerateActive builds one every call (SecureTypes.lua:64); every ready pass, ring look and Missing pass walked it | Walked by pool:GetNextActive (the proxy's plain call, securecallfunction(next), nothing made), EnumerateActive kept for a pool without it (Frames.lua); bench pools got GetNextActive; test simgarbage.lua: the walk 0 KB and the same icons, the four rows that used it well under their pre-fix game figures (ring look 0.83 -> 0.075 KB) | ~0.75 KB a ready pass: ~9-21 KB/s in fights, plus the ring and Missing pass looks | ecc37ff | 10:24 recording (Forever, normal, World, CineMode, fights + Calm Timer 94%, 82 fps, 120 s; vs 06:24): UpdateReadyOnly 45.3 -> 7.6 KB/s (1.6 -> 0.27 KB a call, 0.375 -> 0.197 ms a call, 0.119 -> 0.068 ms a frame, same 0.32-0.34 calls a frame); Drain ring watcher 3.1 -> 0.3 KB/s; Cooldown Missing pass 4.5 -> 0.5 KB/s: more than expected |
| 2026-12-03 | 26. Power bar hooks: a new color table and a compare closure on each of the game's color sets (the ToT's every frame), a redress closure on each power change ("Unit power keep" 11.1 KB/s) | Color filled in place (nothing keeps the old), PowerOwnCompare a file-level function under pcall, Redress made once a frame (Style/UnitStyle.lua); the style-lab stand-in's hooks no longer pack returns in a table (Tools/style-lab/frames.lua: weighed the stand-in, not us); test totredressmatrix.lua (+2): 1000 sets 250 -> 0 KB, 1000 changes 55 -> 0.1 KB (old code checked: fails) | ~11 KB/s + ~13 KB/s (estimate) in fights with a ToT | ecc37ff | 10:24 recording (Forever, normal, World, CineMode, fights + Calm Timer 94%, 82 fps, 120 s; vs 06:24): Unit power keep 11.1 -> 0.0 KB/s; Unit power color hook (new label) 0.0 KB/s at 0.52 calls a frame; whole run 225 -> 142 KB/s |
| 2026-12-03 | 27. Untimed hooks: game-fired hooks outside every label (0.39 ms a frame not timed, 12-03 06:24; the game's frames over 5 ms 109 vs ours 12) | 21 labels: Cooldown Manager hooks (icon SetPoint, buff OnShow, bar Layout x2, RefreshData, no-buff tooltip/art), unit frame parts (kept hidden, given alpha, auras drawn, hidden again, cast bar event), UnitStyle (art clear/pale, text lift, name strip, power color), plate auras RefreshList, combat text timers; profiler counts frames with over 1 / 3 ms untimed, the game's over-5 frames by how much was ours, the worst untimed frame. Also: ns.Guard passes arguments through xpcall where the game's takes them (no table + closure a call), ready.Read's pcall without a closure; test newtimers.lua (+25) | names the untimed 0.39 ms in the next recording; Guard: its table + closure on every guarded call | ecc37ff | 10:24 recording (Forever, normal, World, CineMode, fights + Calm Timer 94%, 82 fps, 120 s; vs 06:24): not timed 0.390 -> 0.066 ms a frame; the game's figure 1.227 -> 0.885 ms a frame, Over5Ms 109 -> 37, Over10Ms 13 -> 3 (Over1Ms 2149 -> 2973); every new hook label reads ~0 (none over 0.004 ms a frame), so they did not hold the 0.39; frames with over 1 / 3 ms untimed: 34 / 2 in 9874, worst 3.28 ms; game's over-5 frames half or more untimed: 6. Not known: what the 0.39 was (fewer collections from less garbage is a guess, not checked) |
| 2026-12-03 | 28. Minimap quest areas look every 1.5 s while moving: in a fight you're always moving, 23 KB a look (11.6 KB/s, 12-03 run) | Moving, looked at again only 20 yd from where it last looked (questLook.MOVE), else the 10 s look; one more after you stop; unreadable place (instance) as before (UI/NodeSweep.lua); test questlookidle.lua (+4): 30 s circling within 10 yd 3 looks (was ~20) | ~10 KB/s in fights | ecc37ff | 10:24 recording (Forever, normal, World, CineMode, fights + Calm Timer 94%, 82 fps, 120 s; vs 06:24): quest areas look 11.6 -> 7.2 KB/s, 0.50 -> 0.32 looks a second (22 KB a look): ~4.4 KB/s saved, under the ~10 expected; a look every ~3 s fits moving most of the run (20 yd at run speed), not checked against the route |
| 2026-12-03 | 29. Quest stand-in (Show just that quest, a quest the tracker had no room for) rebuilt every 0.2 s with nothing changed: at ~5 frames passes a second nearly every pass, each reading the quest log's objectives (new tables), titles (gsub) and a sort closure; plus a closure a pass and one per drawn quest a pass (quest tracker focus 0.8 -> 7.6 KB/s, 10:24 run: focus on 399 passes vs 131, ~2.3 KB a focused pass vs 0.56; whether the stand-in was up: not recorded) | Rebuilt only when its quests, where it goes, the tracker's scale, the model block's place or visibility, or the quest log (QUEST_LOG_UPDATE, QUEST_WATCH_LIST_CHANGED) changed, and every 2 s anyway; Follow and Build file-level functions under pcall, the quest list compared in place, no key string (UI/QuestStandIn.lua); the drawn quests' bottoms by focus.BlockBottom, made once (Frames.lua); counts "quest focus: stand-in rebuilt / kept"; test queststandinrebuild.lua (+13): 100 passes 18 s 50 -> 8 rebuilds, 87 -> 10.7 KB (old code checked: fails), each change rebuilds at once; /cine debug perf step queststandin (KB a call) | up to ~6.8 KB/s while a stand-in is up (if it was the cause) | - | run qc22c 10:53 (Forever, quest 500): 0.045 ms and 0.073 KB a call, nothing changing (no old-code figure in game; offline 0.87 -> 0.11 KB a pass) |
| 2026-12-03 | 30. Fight-end frames pass: 8-10 ms once per fight end (10:24 run: 10.1 and 8.8 ms, both 0.0 s after it; 06:24: 7.2), applying 4.3-5.0 ms of it unnamed, combat list 1.4-2.0 (its kept ticks dropped at PLAYER_REGEN_ENABLED) | Each bar's frames that take clicks found once and kept (entry.clicksKnown); a fight's end turns off the kept ones taking clicks, no walk; walked again only on an Edit Mode layout change (EDIT_MODE_LAYOUTS_UPDATED) or the bar's child count changed, 2 bars a frame at most, with kept child lists (no table a frame) (Frames.lua UpdateEntryClicks); test clickswalkmatrix.lua (+19): 18 bars x 12 buttons, two fights: fight end 666 frames read and 57 KB -> 0 and 0.00 KB (old code checked: fails), same buttons off and back, a late button and a layout change walked again, the game's own off kept. Before that: applying split in five timed parts while profiling (kept faded (put back, clicks), fading, secret curve, chat background, resource rows; Frames.lua, test newtimers.lua +1). Replay bench (calibrate-took-forever, saved settings, fine clock): the fight-end pass 2.9 ms, kept faded 1.15 vs ~0.4 usual; the bench's frames take no clicks (IsMouseClickEnabled: no), so the click walk can't show there. Suspect (not known): UpdateEntryClicks' ClicksOff walk after a fight (a table per frame, SetMouseClickEnabled per protected button); /cine debug perf step clickswalk times it | names the 4-5 ms | - | run qc22c 10:53 (Forever, Elwynn, CineMode, 170 managed, out of a fight): the click walk 5.77 ms and 270 KB a walk (worst 6.35), 18 faded bars, 180 frames turned off: the fight end's applying cost found, and ~270 KB of garbage each fight end; after the fix, run q9ea0 11:05 (Forever, Stormwind, CineMode, same 18 bars, 180 frames): 0.34 ms a walk (worst 0.70), 0.00 KB |
| 2026-12-03 | 31. The Update tick's second half (effects, tint, letterbox, CVars, music, plates, ready icons, tooltip, taxi; ~0.53 ms a run) ran with every busy tick: 28 a second walking with nothing of its own moving | Its own pace (Core.lua idleTick.RestDue): every tick in a fight, a fight's start/end, CineMode changing, the first tick after a hard wake, plates woken, a tooltip hold, a demo or preview, or one of its parts moving (idleTick.RestMoving: plates not quiet, a tint blend, the letterbox, a music fade, a ready icon, a flight); else every 0.1 s, its elapsed capped at MAX_STEP; counts "tick rest: waited / ran: why"; old code ns.perfOld.rest; test idletick.lua (+19); /cine debug perf step tickpace | ~0.05 ms a frame in fights, up to ~0.12 walking | - | - |
| 2026-12-03 | 32. Whole frames passes (~2 ms each) held by the quest tracker (always "not cheap") and by a cast fade's pace; in a fight with only fades left, every fightWait | The tracker fades in the cheap step (its focus tick there too), a cast-paced fade in the step (its time from the cast's end), and fades only in a fight wait fightSettledWait (0.5 s) (Frames.lua, Core.lua); old code ns.perfOld.cheap / fightWait; test fadecheap.lua (+5: 95 steps, 0 passes held by the tracker, the quest drawn as the old code, a cast fade full as the cast ends, an interrupt's pass at once); tickpace step | ~2 fewer 2 ms hitches a second | - | - |
| 2026-12-03 | 33a. Plate parts keeper's half-second sweep walked every plate's every part (~0.86 ms a sweep at 40 plates, a city) to let go parts of gone plates | Each held part keeps its unit frame (heldOn); the sweep lets go parts whose unit frame isn't on a plate; the whole walk every FULL_WALK (10 s), or at once for a part with no unit frame (Plates/PlateParts.lua); old code ns.perfOld.keeper; test platekeeper.lua (+8); tickpace step | most of ~0.86 ms twice a second in cities (~0.03 ms a frame) | - | - |
| 2026-12-03 | 33b. Marks When check (twice a second) worked out every plate's rows with an aggro or tapped row on: ~40 friendly plates in a city | With no Distance row on, plates that plainly can't attack you (a known false UnitCanAttack, no aggro or tapped row last time) are skipped (ns.plateMarkCheck.PlainlyFriend); old code ns.perfOld.markAggro; test platemarkskip.lua (new: same marks as the old code, 58 vs 108 plates worked out); tickpace step | most of the check in cities | - | - |
| 2026-12-03 | 34. UpdateReadyOnly set every icon's alpha and slid every bar each tick between passes, and centered the icons every pass | Alpha and slide loops only while something moves (ns.readyPace.moving, which also keeps fix 31's tick); CenterCooldownIcons only when the targets changed, a buff hid, or once a second (Frames.lua); old code ns.perfOld.ready; test cooldowngrid.lua (+5: same alpha and place every tick, SetAlpha 66 -> 35, placings 27 -> 5); tickpace step | part of UpdateReadyOnly's ~0.2 ms a call in fights | - | - |
| 2026-12-03 | 35a. Every target or mouseover fade tick refreshed every plate (RefreshAllPlates): a city's 40 plates for the 1-3 that fade | Only the fading plates (ns.plates.MarkFading/RefreshFading, Effects.lua); old code ns.perfOld.plateFadeAll; test platefadeonly.lua (same alphas every tick, full refreshes 221 -> 15 in 263 ticks); platefix step a | most of UpdatePlates' cost while a fade runs (bench city walk 0.031 -> 0.020 ms a frame) | - | qd451 (Stormwind, 40 plates): a fade tick 1.543 -> 0.012 ms, 1.58 -> 0 KB (nothing fading in the bench: a real fade's 1-3 plates add their own refresh). Confirmed |
| 2026-12-03 | 35b. Enemies in yd look asked every plate's kind (PlateKind), friends too | A plate UnitIsFriend says is a friend skips it; the own plate asked once a look (Effects.lua NearUpdate); old code ns.perfOld.nearAll; test platedistance.lua crowd (kinds asked 31 -> 1, same plate inside); platefix step b | ~0.1-0.3 ms a look in a city with the row on (not measured: the bench doesn't model UnitIsFriend) | - | qd451 (40 plates): 0.268 -> 0.140 ms a look; KB unchanged (1.57). Confirmed |
| 2026-12-03 | 35c. Marks When check worked out every plate in one frame (40 in a city: the spike) | Spread 8 plates a frame (ns.plateMarkCheck.WalkStep, its walker frame; PlateParts.lua); old code ns.perfOld.markWalk; test platemarkskip.lua spread walk (same answers, 40 -> 8 a frame, done in 5 frames, lookups 200/200); platefix step c | the check's worst frame ~1/5 at 40 plates; total unchanged | - | qd451 (40 plates): its frame 0.769 -> 0.383 ms avg, p95 1.157 -> 0.583: halved, not 1/5. ~0.29 ms of it comes with 0 plates too (q4501): not the walk, not yet known what. Lead |
| 2026-12-03 | 35d. Calm plates roll every 0.5 s (plates coming and going in a city) | 2 s while ns.SlowChecks (ns.plates.FilteredWait); a quest log change asks one at 0.5 s (ns.plates.RefreshSoon from QuestMobs); old code ns.perfOld.plateRefreshEvery; test platerefreshslow.lua (1.60 -> 0.45 rolls a second calm; settings open and fights 1.60; quest change seen in 0.42 s); platefix step d | ~70% of the calm roll's cost (bench refresh step 0.011 -> 0.005 ms a frame) | - | qd451 (40 plates, standing still): 1.00 -> 0.50 rolls a second. Confirmed (half, not ~70%: fewer plates coming and going than the offline test) |
| 2026-11-30 | 24. Personal mana cost: its trace lines built on every power tick for 2 s after each cast, then dropped unless logging (Style/PersonalManaCost.lua) | Built only when they'll be logged; test manacosttrace.lua: 295 -> 166 KB per 1000 ticks offline (the rest: the handler's other work) | ~0.13 KB a power tick in a player's copy | - | - |
| 2026-12-03 | 36. The mouse in CineMode: ns.Pace read the cursor every frame (out of CineMode too) and a move held the tick at full pace (~33/s) for a hover probe answering ~16/s; the probe asked all ~170 faded frames each move (0.54-0.61 ms; old split over the world: buffs 2 frames 0.17-0.20 ms, chat 36 frames 0.13, bars 20 0.08-0.11, focus-only 70 0.04, raid parts 40 0.03) | Cursor read every 0.06 s only while it can bring something up (none out of CineMode with no unit part hidden); a move runs the probe at once (framesPass.MouseProbe) and the tick only if it changed something; the probe keeps focus-only answers while the frame under the mouse stays, and gives buffs/chat/tracker/rect/spot frames screen boxes (0.5 s, or UNIT_AURA/UI scale/Edit Mode/quest/loading events; off while Frames follow you moves frames or in Edit Mode); raid parts skipped. Old code ns.perfOld.hover; tests hoverbox.lua (same answers as the old probe on a 447-point path, every kind), idletick.lua (reads, pace), hoverstandin.lua; bench perf hoverprobe | probe ~0.6 -> ~0.15 ms; ticks moving ~33 -> ~10-16/s | - | q9305: boxes never used (Frames follow you counted resting frames as moving): probe 0.535 -> 0.433. Fixed; **q4e26 (Forever, Stormwind, 145 faded, 94 fps): probe over the world 0.610 -> 0.160 ms, over a faded frame 0.734 -> 0.116; mouse walking: ticks 31.9 -> 17.5/s (over the world 32.0 -> 12.3), cursor reads 95.4 -> 24.8/s, us 0.485 -> 0.427 ms a frame; hover seen 0.015-0.062 s after reaching the frame (old 0.000-0.033). Confirmed** |
| 2026-12-03 | 36. Garbage cut (/perf garbage; plan from the 10:24/06:24/13:12 runs). Each old code behind ns.perfOld.<name>; offline Tools/offline/garbagecut.lua (same answers, ALL PASS); bench perf garbage (old vs new, same run) | a. Camera rows' scene groups rebuilt every second (~3 KB) with nothing changed; Death Vision asked IsCameraOffHere every 0.25 s while alive. Now the second's check compares kept scene values (no tables); asked only as a ghost (CameraRows.lua, DeathVision.lua; sceneGroups, deathAsk). b. ApplyTint: grade closure + ~6 tables a redraw, ZoneTint's {1,1,1}: scratch tables, GradeTint, a shared NO_TINT (copies for the options page) (Tint.lua; tint). c. Quest givers look: tracking menu read each look (a game table an entry), strsplit, names joined each look: kept till MINIMAP_UPDATE_TRACKING, one match, joined on change (QuestGlow.lua; questLook). d. Kept cooldowns all forgotten on every SPELL_UPDATE_COOLDOWN: now only the cast spell's, by name; all on no spell, a category, an unreadable name, other events (Frames.lua; cooldownForget). e. Range rings: per-plate answer tables reused, plates' orders kept when a re-read finds the same rings (Frames.lua; rings). f. Unit dress lists/art/bars/power tint reused (UnitStyle.lua; unitDress). g. Tooltip name read/compare without closures (Effects.lua; tooltipName). h. Frames list scan: kept child/region lists (Frames.lua): reverted, no gain measured (user, 2026-12-03). i. Frame guesser leaves our own addons out (FrameGuess.lua; ownAddons) | ~15 KB/s calm (a 3, b 3, c 9, g up to 3), more in fights (d) | - | qb0e7 (Forever, Wetlands, CineMode, calm), KB a call old -> new: scene groups 3.96 -> 0 (0.082 -> 0.031 ms); IsCameraOffHere 3.93 -> 0.14 (0.152 -> 0.088 ms); tint redraw 1.15 -> 0; quest givers look 9.17 -> 0 (0.129 -> 0.040 ms); ready pass after another spell's cooldown event 5.11 -> 0.06; tooltip name 0.23 -> 0. Confirmed. Not shown: rings 116 -> 114 KB a re-read (the spellbook read itself is the game's tables; 0 re-reads in 5 s standing: fights unmeasured); unit dress 0 -> 0 (nothing dressed: the page at the game's look); frames list round 20.4 -> 22.9 KB (no gain measured: 36h reverted); frame guesser not exercised (no helper loaded; offline only). No recording yet for KB/s before/after |
| 2026-12-03 | 37. "(not timed)": what of the game's figure no label named (0.066 ms a frame 10:24; 2.0 at 13:12, a run started 9 s after a /reload) | Every file's events, scripts, hooks and timers named: ns.TimedFile (Modules.lua) gives each file shadow CreateFrame / hooksecurefunc / C_Timer: a plain frame's OnEvent timed per event "<file> <EVENT>", OnUpdate/OnShow/OnHide/OnSizeChanged/OnValueChanged/OnAttributeChanged "<file> <script>", hooks "<file> hook <name>", tickers "<file> ticker", After/NewTimer "<file> timer" only while recording; a handler timed already left as it is; GetScript hands back the handler set. ~140 files one line; Frames.lua, PlateParts.lua per-call ns.Timed* (200-local cap); ~55 game-frame sites ns.TimedHookScript / TimedSetScript; Options.lua left (cap, settings UI). Tools/perf/untimed.py lists every site (--check: a new hot site not timed fails; untimed-known.txt 73 known, mostly settings windows); test timedfile.lua; /cine debug perf step untimed | names, saves nothing itself; not recording: one call + a check per handler, as ns.Profiled | - | qbe98 17:03 (Forever, Wetlands, CineMode, 91-101 fps, 30 s each, started 30 s after load): standing the game 0.473, ours 0.362, **not timed 0.111** ms a frame; in a fight 0.637 / 0.554 / **0.083**; frames with over 1 ms untimed 0.001 a frame, over 3 ms 0. Newly named rows (not counting wrappers of old labels): none over 0.005 ms a frame (Frames.lua clock box OnUpdate 0.005, CombatSoundRules timer 0.004, ShoulderCam hook SetPoint 0.004 at 0.71 calls a frame, CombatTextStyle timer 0.004, RangeHint ticker 0.003). "Core.lua OnUpdate" 0.12-0.21 and "Diagnostics.lua ticker" 0.03-0.04 were the Update tick's and the feature loops' old labels under a new section (their /cine debug loops closure and loop.tick weren't marked timed): fixed after the run; **qb6d1 17:11 (same place): "Update tick" its own section again, no new label holding an old one's time (step verdicts); not timed standing 0.092 (game 0.359, ours 0.268), fight 0.115 (0.753 / 0.638); the new labels' sections 0.013 standing, 0.041 in a fight, top Shoulder Cam hook SetPoint 0.008 at 1.31 calls a frame. Confirmed**. So the not-timed ~0.1 ms isn't our handlers; left in it (not measured apart): the profiler's own watcher (4 game metric reads a frame), each timed call's bookkeeping outside its own time, Options.lua's handlers, EventRegistry callbacks, templated frames' scripts. The 13:12 2.0 ms: login builds (fits: 30 s after load now 0.11; not proven, a different place and run) |
| 2026-12-03 | 38. Frames over 5 ms in play, traced by owner (Profiler.lua: every frame over 5 ms, ours and the game's, by its biggest section > its part with the most own time). City recording forever-1796346456: 7 of 5301 (no repeat owner). Fight forever-1796346838: 12 of 5375, all at a fight's start or end | 38a Drain ring: one hidden tooltip a look (ringTipAll), test cdmringtipbudget.lua. 38b CVar writes of the value already there skipped (cvarSameWrite), test cvarsamewrite.lua. 38c Unit frame parts at a fight's end on the next frame (partsRegenNow). 38d Enemy names stay on plates through the Calm Timer as the plates do (namesDropAtCalm, the user's OK), test namescalmtimer.lua | Fight's end frame -2.4 (ring) -0.8 (parts) -2 to -6 (each name SetCVar 1.0-2.6 ms, 4 at the end, 4 at a pull within the Calm Timer) | this commit | qd368 (38a-c only, A/B one fight each): game 0.587 -> 0.508 ms a frame, Over5Ms 15 -> 11, Over10Ms 2 -> 3 (fights differ). Ring at a fight's end 2.3-2.6 -> 1.1-1.8 ms (rest of it not known: "Drain ring: hidden tooltip" timer added). 38d not measured in game (the user: no more fight runs); its writes counted offline |
| 2026-12-03 | 39. Steady cost through a fight (run q9f9c, Forever, Westfall, 98 fps, recorded: 0.512 ms a frame in the rows, 108.5 KB/s; update tick 0.234 at 70 runs a second, half its frames held at full pace by UNIT_SPELLCAST_START/STOP and target changes; Text on You loop 0.030; combat text loop 0.021; plate cast bars' hook every frame on every bar) | a. Text on You board: moves, alpha and scale set only when they change (SelfTextStyle.lua; selfTextBoard), test selftextstyle.lua 16: 2676 -> 1005 calls, same every frame. b. Combat text numbers' step: alpha set only when it changes (CombatTextStyle.lua; ctStep), test ctstepalpha.lua: 512 -> 211 sets. c. Plate cast bars' per-frame hook: the look kept between the bar's events and settings changes, the seconds-left text written only as its tenth changes, no closure a frame (PlateCastStyle.lua; castHook), test castkeep.lua: writes 171 -> 34, looks 354 -> 98, same text every frame. d. The target colors' every-frame painter put away when the 0.1 s timer takes over (PlateParts.lua paintTimer.Tick), test platepool.lua. e. In a fight, a cast start/stop/interrupt or a target/focus change holds the tick's full pace only till its second half ran once after it, not the whole 0.2 s (Core.lua idleTick FIGHT_WAKE / busyShort / SettleDone; castHold), test fightwakehold.lua: frames at full pace with a cast every 0.75 s 27% -> 0%; idletick, tickrestmatrix, settleholdmatrix, restpacematrix pass. Bench /cine debug perf fightcost (alternating 2 s windows, the fixed loops and the tick timed apart) | ~0.05-0.1 ms a frame in a fight (a-d ~0.03-0.05, e: the tick's runs a second about halved) | this commit | q9f9c (a-d, whole-addon 5 s windows): cast bar hooks 98 -> 11-18 a second; the whole-addon figure swung 0.41-0.57 between windows, more than the fixes: not shown. The tightened bench (q3814/q2b53) never ran: the user, no more fight runs. a, b, d, e offline only; saving in game not measured |
| 2026-12-04 | 40. Camera director's guard standing still (run qa976, Westfall, CineMode off: 32.8 runs a second on 36% of frames, no wake noted) and the camera script watcher woken by each director decision to find nothing (4.5/s in CineMode, 5.6 out) | a. The guard's quiet step 1 s instead of 0.25 s; what it looked for now wakes it: menu windows (OnShow/OnHide on ns.WINDOWS + GameMenuFrame, BarberShopFrame), the Calm Timer's end (a timer at ns.CalmLeft), the sheathe key (0.25 s steps for 1.5 s), empowered casts' events. Left on the step: row rules' words with no event, Chat Cam's conversation start/end. Every start and awake frame named (ns.directorStats.rest, "director awake: why"); SetLive's start noted ("turned on": likely qa976's unnamed wake). Old code ns.perfOld.directorQuiet (Camera/Director.lua), test camerarestmatrix.lua 11-17. b. Settled (no trigger, nothing playing), a decision wakes the watcher only when its trigger changes (ns.ScriptWatcherDecided); old code ns.perfOld.scriptWatcherWake (Camera/CameraScripts.lua), test scriptwatchermatrix.lua (5 unchanged decisions: 5 -> 0 wakes). Bench /cine debug perf guardrest | the guard's rest steps ~4 -> ~1 a second; watcher wakes standing still to ~0 | 8567fd92, 40a9ca05 | q2892 (Forever, Stormwind, 8/8 PASS): timer steps CineMode on 3.3 -> 0.8/s, off 3.7 -> 0.8; decisions on 4.3 -> 2.5, off 3.7 -> 1.4; watcher wakes on 4.3 -> 0.0, off 3.7 -> 0.0; no stray runs. qa976's 32.8/s came back only with every rest fix turned back; awake frames now all "not quiet", next to "tick busy: tooltip shown (Tooltips page on)" (lead: the pace stays busy after tooltips the director doesn't use). Confirmed |
| 2026-12-04 | 41. Tooltip Show hook garbage (recording forever-1796363250, 00:47, Forever, CineMode, World, 70% fight: "UI/TooltipParts.lua hook Show" 31.1 KB a second, 11.02 KB a call, 0.0334 calls a frame; 20:28: 7.5 KB a second, 0.0034 calls a frame, ~22 KB a call. The growth was calls: OnTooltipCleared 0.34 -> 2.6 a second, a hovered tooltip refilled by TOOLTIP_DATA_UPDATE in the fight, each refill cut again in the hook's RunPendingCut; no commit to the file since) | Each cut (LinesToCut) read the whole quest log again (C_QuestLog.GetInfo, a table per entry), made tables for its word lists and a closure per line: quest titles kept till QUEST_LOG_UPDATE, kinds and texts tables made once, faction-line answers kept per text (200 at most), the reads as file-level functions; the Show hook's FrameUnit reads the owner's unit before asking for the tooltip's data table (UI/TooltipParts.lua; old code ns.perfOld.tooltipCut). Card 2026-12-04-tooltip-cut-garbage.md; tests tooltipcutgarbage.lua (251 checks: same cut old and new, 46.3 -> 2.7 KB a cut with 25 quests), tooltipcutmatrix.lua (221 cells, 0 changed since HEAD) | ~25-30 KB a second off the hook while a refilled tooltip is up (11 KB a call -> ~1-2 with the game's data table); CPU a little less (no quest log walk a cut) | this commit | q2966 (Forever, Ironforge, 45 quest log entries, CineMode on, tooltipnowait cutkb: the game's RefreshData 10 times each way): the cut alone 89.03 -> 0.22 KB a call; a whole refill (the game's part too) 105.2 -> 16.0 KB and 0.442 -> 0.322 ms; same lines shown, 0 errors. Confirmed (the hovered NPC showed one line: the lines check was thin there; the offline matrix holds the rest) |
| 2026-12-04 | 42. Update tick, the half of Cinematic's cost (recording forever-1796363250, 00:47, Forever, CineMode, World, 70% fight: 0.60 runs a frame, 0.268 ms a frame, 35.9 KB/s; 20:28: 0.234). Busy frames, not the calm sleep: "settling: PLAYER_TARGET_CHANGED" 21% of frames, "settle let go early" 17% (each target change: the 1.5 s fade of your target's frame and plate at full pace; settlecheck's saved holds let go at +1.46-1.48 s = fadeInTime). The second half ran 0.19 a frame (16/s), "plates woken" its top reason (9% of frames): every tick of a plate's fade ran the whole plates pass (UpdatePlates 0.337 ms a call) and every other part (~0.32 ms: ready icons 0.155, CVars, combat rows, tint, music, tooltip). Standing still (bench calibrate-still): the tick awake every frame for each 5 s scan's pieces, 7% of frames | a. The plates' fade step: after the first whole pass, a tick where only your target's or the mouse's fade moves steps just those fades and their plates (ns.plates.FadeStep, Effects.lua; ns.perfOld.plateFadeOnly). b. The second half's plates-only runs between its 0.1 s whole runs while that fade step is the one thing moving (idleTick.RestDue, Core.lua; ns.perfOld.restPlatesOnly). c. Asleep between a scan's pieces (Core.lua tick; ns.perfOld.scanSleep). d. The tick's profiler count names made once each (idleTick.CountName): the recordings counted their texts as the tick's garbage. Cards 2026-12-04-plate-fade-step.md, 2026-12-04-tick-scan-sleep.md; tests platefadestepmatrix.lua (11 cells, 4 changed as declared), platefadeonly.lua (fade step alphas tick by tick = the whole pass's, 1315 values; whole passes 280 -> 7), idletick.lua (plates-only runs: plates every tick, the rest every 0.1 s, their time carried), tickrestmatrix.lua (same settled states with every new flag off; cells tick-sleep-states) | a+b: per target change ~1.5 s x 33 ticks of ~0.66 ms -> ~0.05 + a whole run every 0.1 s: est. 0.03-0.05 ms a frame at the 00:47 rate of target changes. c: ~0 ms (early returns are a few us), frames awake standing still 25% -> 21%. d: profiling only | this commit | Bench, compare.py (plain, your settings): calibrate-range (target changes): the tick's reads 2827 -> 2244 a second, PLAYER_TARGET_CHANGED garbage 1.9 -> 0.6 KB/s, every visible change the same (219.6 a second both), time within the bench's noise (+0.066 then -0.005 on a rerun); calibrate-still: the same calls, +0.002. Profiled calibrate-range: "plates woken" runs 0.045 -> 0.008 a frame, plates-only 0.014. In game q5c49 (Forever, CineMode, Tab-targeting about once a second for 15 s, plain): 5.5 plate fade steps and 2.5 plates-only runs a second against 15.9 whole second-half runs, the tick 19.1 whole runs a second; holds let go at +1.44-1.51 s, none late at the quiet pace; 4 PASS, 0 errors. So the plates-only runs cover only ~14% of the second half's runs while targeting: what keeps the rest whole is not known (that run was unprofiled: no "tick rest ran:" reasons; the tint came up at +1.4-2.0 s in 3 of 4 target holds). Run qcc67 (the same step naming each whole run's reason; 29 target changes in 15 s): 17.4 fade steps and 10.3 plates-only runs a second against 10.5 whole; the whole runs' reasons a second: the 0.1 s pace while plates move 3.7 (+ 0.7 + 0.4 quiet), a hard wake 1.7, the tint moving 1.7 (+0.3), plates woken 0.9, a frames pass since (dirty) 1.1. So the whole runs are at their designed floor (10 a second, plus one per change and the tint's own fade): the plates-only runs take every tick above it. q5c49's "14%" was the 0.1 s pace counted against fewer target changes, not a miss |
| 2026-12-04 | 43. The tooltip cut worked every line out again on each refill of the same unit's tooltip (row 41's cut, after its fix: ~0.04 ms offline, the game's data table and Questie's lines asked for each time) | Each line's part kept for the last unit: the same GUID, the same lines word for word, the same UnitCanAttack and Questie switch take the parts kept (the columns read each time); forgotten at QUEST_LOG_UPDATE; units only, never with a secret line or GUID (UI/TooltipParts.lua keptParts; old code ns.perfOld.tooltipPartsKept). Card 2026-12-04-tooltip-cut-kept-parts.md; tests tooltipcutgarbage.lua (269 checks, +18: same cut kept and worked out, what forgets them), tooltipcutmatrix.lua (221 cells, 0 changed since HEAD) | a refill's cut 0.041 -> 0.013 ms and 2.66 -> 0.14 KB offline; with Questie, its lines' table and closure skipped too | this commit | qc9a2 (Forever, Westfall, Defias Smuggler, 4 quest lines, Level/Quest out in both columns, tooltipcut kept: the game's RefreshData 10 times each way): kept parts used 10 of 10 refills, a cut each, same rows, quest lines cut both ways; the cut alone 0.050 -> 0.030 ms, 0.27 -> 0.28 KB (noise); a whole refill 0.374 -> 0.368 ms, 24.73 KB both (the game's rebuild is the rest). Confirmed: ~0.02 ms saved a refill, garbage unchanged in game (the offline 2.66 KB was the mock's data table). q1205 / qfc9a: the test's setup cut nothing (a quest mob skips the wait: its After column), fixed |
| 2026-12-04 | 44. Garbage cut 2 (/perf from recording forever-1796363250, 00:47, Forever, CineMode, World, 70% fight: 109 KB/s; the tooltip's 31 already cut by 41/43). a. A fight's ticks made in three fresh tables (265 rows) at its start and at its end: ~63 KB each (124 KB a fight offline). b. The Issue Reporter looked for every frames list round (every 5 s): UIParent's children and their regions walked, ~10 KB a round, though Blizzard_PTRFeedback loads only on test clients. c. The minimap quest areas look: a GetWorldPosFromMapPos vector (~2.5 KB, its mixin copied) for you and each quest, 17.7 KB a look. d. A full rule facts working out: 12 new axis sets and 5 closures, 1.66 KB. e. Small: UpdateWhen's closure (plate marks, 2/s), the swing bar's debug text made with debug off, CooldownRowAny's default test closure, Mend's { any = true }, the raid scanner's throwaway tables | a. One kept set, wiped (Frames.lua tickTables.fightTicksStore; ns.perfOld.fightTicks). b. Looked for only while Blizzard_PTRFeedback is loaded, or the client can't say (ns.IssueReporterPossible; ns.perfOld.issueReporter). c. The map's three corners read once per map, each spot's yards a plain sum; a corner unreadable: as before (UI/NodeSweep.lua questLook.Corners/World; ns.perfOld.questCorners). d. Two sets an axis swapped (RuleAxes.lua; ns.perfOld.axisSets), Want/Plain/Shown/Ask made once (Frames.lua tickTables.FactsWant etc.; a nested forced working out puts the outer's words back). e. Each made once or skipped. Counters for the open leads: ns.garbageCount (range spell reads and spells a read, full rule facts, Cooldown Manager info asks, spell cooldown asks and secret ones). Tests: combatshownhold.lua (+3: same frames, 124 -> 3.2 KB a fight's start and end, rows afresh each fight), questlookidle.lua (+8: same places, 0 game calls a look, 41.9 -> 11.9 KB per 50 looks, secret corner falls back), garbagecut.lua (+19: sections 7-11), simgarbage.lua (12 rows now "well under the game's figure from before" till recorded again; peeks and minimap reveal back within 2x), perftest.lua (+3); bench perf garbage2 (old vs new, then counts 15 s still and 25 s in a fight) | ~10-13 KB/s in this recording's mix: a ~2-2.6 (2 lumps a fight), b ~2, c ~3, d ~1.6-2 in the combat list and more across its callers, e ~1-2 | - | q1d09 (Forever, Westfall, level 14 warlock, CineMode, 170 managed, 8 quests on the map; old vs new same run): list round 18.57 -> 9.52 KB, 1.90 -> 1.47 ms; quest areas look 26.19 -> 9.80 KB, 0.122 -> 0.099 ms; full rule facts 1.03 -> 0.19 KB (0.19 left: not known); place groups 0 KB. Counts a second, still / fight (the fight ended inside its 25 s: short): full rule facts 1.93 / 8.36 (so d saves ~7 KB/s in fights, more than expected); range spell reads 0 / 0.24 at 18 spells (~1.6 KB/s: lead 1 smaller than the ~4 guessed); Cooldown Manager info asks 0 / 3.16 (~2.4 KB/s at ~0.75 KB); spell cooldown asks 2.40 / 4.32, 3.60 of them secret (~1.4 KB/s of tables that say nothing) |
| 2026-12-04 | 45. Garbage cut 3 (row 44's fight counts, run q1d09). a. A Cooldown Manager icon's spell asked of C_CooldownViewer.GetCooldownViewerCooldownInfo, a new table each: 3.16 a second in a fight (~2.4 KB/s). b. The bar spells' ranges read every 3 s, C_Spell.GetSpellInfo a table each for 18 spells (~1.6 KB/s in a fight, the same out of one where an ask comes). c. Spell cooldown asks whose answer is secret: 3.60 of 4.32 a second in a fight, a table each that says nothing (~1.4 KB/s). d. The plate marks walk: a new list from C_NamePlate.GetNamePlates() each check (2 a second while an aggro or Distance mark row is on) | a. The icon's own kept info first (GetCooldownInfo: the game's self.cooldownInfo, overrides set by CooldownViewerItemData.lua SetOverrideSpell); a secret field or none: asked as before (Frames.lua ItemSpell; ns.perfOld.itemInfo). b. Read when your bars, spells, form or talents change (rings.watch's events) and once a minute; every 3 s only while the last read skipped a secret action or range (Frames.lua LookForRangeSpells, rangeSpells.secretSkipped; ns.perfOld.rangeLook). c. C_Secrets.ShouldSpellCooldownBeSecret asked first (a plain yes/no): true = not asked, nothing (Frames.lua AskCooldown, ns.garbageCount.spellCooldownSkipped; ns.perfOld.cooldownSecretAsk). Not known yet: that the predictor always agrees with GetSpellCooldown (bench checks every kept spell, in and out of a fight). d. The units with a plate up kept from NAME_PLATE_UNIT_ADDED/REMOVED (rebuilt from the game's list at PLAYER_ENTERING_WORLD), their plates into one kept list (Plates/PlateParts.lua ns.plateMarkCheck.PlatesUp; ns.perfOld.markList). Tests: garbagecut.lua (+27: sections 12-15), platemarkskip.lua (plates told to the counter as the game does), perftest.lua (+3); bench perf garbage2 (markplates old vs new, the kept plates = the game's list, each Cooldown Manager icon's spell = the Cooldown Manager's, the secret predictor against GetSpellCooldown, and the counts with the skipped asks) | ~5 KB/s in a fight: a ~2.4, b ~1.4 (if fight reads aren't secret; else ~0), c ~1.4 (if the predictor agrees); d ~0.1-1.4 by plates up (40 plates in a city: ~0.7 KB a list, 2 a second) | - | q12d6 + qe687 (Forever, Westfall, warlock, CineMode, a fight from a hands-off start): in a fight a second, Cooldown Manager info asks 3.16 -> 0; range reads 0.24 -> 0.04 (fight reads not secret: ~1.3 KB/s saved); spell cooldown asks 4.32 (3.60 secret) -> 1.40 asked (0 secret) + 2.28 not asked as secret (~1.4 KB/s saved); plate walk list 0.09-0.12 -> 0 KB a check (1-2 plates). 15 icons' spells = the Cooldown Manager's, out of a fight and as it starts; the secret predictor agreed on all 3 kept spells both times (only 3 spells: wider not known). Forever's plates have no namePlateUnitToken (UnitFrame.unit only): the bench's first plate check read only the token and failed, the walk itself reads both |
| 2026-12-04 | 46. Standing still (recording forever-1796405615, 12:33, Forever, CineMode, World, calm, solo: 0.179 ms a frame, 28 KB/s): the drain ring retried the hidden tooltip of a tracked buff with neither number every 10 s, a build for each rank and each number (absorb, charges): 0.4 looks a second at 1.13 ms (worst 2.25) and 40 KB each, its tooltip 0.67 ms; 16 of the 28 KB/s and every one a 1-2 ms frame | One build read for both numbers (TipRead: every reader with none for that ID); a tooltip with no number waited for longer each time, 10, 20, 40 s ... 5 min (TipWait); the size retry's timer goes by the soonest due (tipBudget.soonest), not every 10 s. The description still read every look (late text found at once). ns.perfOld.ringTipEach: the old way. Test cdmringtipbudget.lua (+8): 10 min standing with 3 such buffs, builds 347 -> 17, looks 347 -> 18; bench perf ringlook's new ringtip / ringtip-old | ~16 KB/s and ~0.4 one-to-two ms frames a second standing still; ~0.005 ms a frame | - | bench q666a (Forever, Westfall, CineMode, 13:01): a buff's tooltip read for both numbers 81.7 -> 42.5 KB, 0.869 -> 0.638 ms a read (one build, not two); the longer waits proven offline only (builds 347 -> 17 in 10 min); a standing-still recording not taken yet |
| 2026-12-04 | 47. /perf (recordings forever-1796403968 12:06 fight 0.658 ms a frame, 63 KB/s; forever-1796405615 12:33 calm 0.179; both before rows 45-46). a. In a fight or its Calm Timer each cast at an enemy worked the combat list out afresh (~0.4 ms, ~0.8 a second): Kept compared the cast, which Compute uses only out of them. b. Plate cast bar style: ~6 KB a restyle (WidenEffects' tables and closure for every piece each pass, and still at 100% once anything had been widened; a new saved table for every small piece every pass), and each cast restyled twice (the game's own fill change, then our OnEvent hook): ~9 KB/s in a fight with one plate. c. The frames pass with the mouse still asked all ~170 faded frames afresh whenever its kept answers passed 0.6 s: calm passes come ~1 s apart, so nearly every one, ~0.78 ms against 0.11 kept. d. Spike frames named no part under 0.5 ms (~3.7 of the update tick's 5.7 ms frames unnamed) and said a collection ran only on 8 ms calls; the pull's 1.5 ms of our own and its two SetCVar writes unnamed | a. The cast compared only out of a fight and the Calm Timer (Frames.lua Kept; ns.perfOld.castKept), test combatshownhold.lua (+4: kept in a fight and the Calm Timer, worked out at a cast's start and end out of them; its clock now run.py's fine one, the parts check read 0 now and then). b. WidenEffects with one kept list of pieces, anchors read without tables, small pieces noted in place, nothing walked at 100% with nothing widened (state.widened); SizeBar's points and SizeIcon's sizes filled in place; StyleBorder's black shared; the SetStatusBarTexture hook only puts our fill and color back (a fill turned ours or the game's since: restyled whole) (Style/PlateCastStyle.lua; ns.perfOld.castWiden, castRefill). Test castsizegarbage.lua (new: two bars old and new through sized, back to 100%, 1.3 wide, a piece added, the game's fill set: every piece's size and anchors the same each step; 7.08 -> 0.09 KB a sized restyle, 7.15 -> 0.07 back at 100%, the game's fill 7.53 -> 0 KB, not restyled whole); inertplatestylematrix.lua's changed/cast row runs 2 -> 1 (the user's OK of this fix). c. Answers only aged, the mouse where it was on the same frame: brought up to date the probe's way (tickTables.ProbeAged: focus frames stand with the same frame under the mouse, the rest by their boxes, no early end) (Frames.lua; ns.perfOld.hoverAged). Test hoverbox.lua (+4: parked at 405 points, every aged answer right, 637 asks against 3240 fresh; a buff shown under the parked cursor caught; Frames follow you right). d. Profiler.lua: a spike frame's sections list their parts under 0.5 ms (count, time, top 3 names) and "a collection ran in it" when its memory went down; fight start timed as "fight start: names" and "fight start: other settings" (Effects.lua UpdateCVars), each CVar written counted by name (Core.lua WriteCVar). Tests profilerspikeowners.lua (+4), fightstarttimers.lua (new). Bench perf hover1204 (hover aged and a made sized cast bar, old vs new) | a ~0.3 ms a second in fights with casts (~0.004 ms a frame); b ~8 KB/s in a fight with one plate, more with more; c ~0.6 ms a calm pass, most of the calm over-5 ms frames; d profiling only | this commit | q7e38 (Forever, Westfall, CineMode, hands off, 8/8 PASS, 0 errors; old vs new same run): c. a pass with the answers aged 2.083 -> 1.720 ms (worst 3.08 -> 2.93), 0.59 -> 0.10 KB: ~0.36 saved, not the ~0.6 expected (the boxes are measured again each aged pass, past their 0.5 s; not split yet); same frames hovered (none: the mouse over the world, a thin check; the offline 405 points hold the rest). b. a made sized cast bar 0.400 -> 0.348 ms a restyle, 6.87 -> 0.50 KB (offline 0.09: the rest is the real game's), same widths. a not in game (needs a fight): offline only. d not recorded yet. **c split (q8aee, q87b0, same place):** the bench's passes come a frame apart, so its boxes stayed fresh (0.7 measured a pass): its 2.08 -> 1.56-1.72 saving is not play's. With every box measured again, as passes a second apart are in play: 27.9 boxes a pass, 2.153 ms and 1.20 KB a pass against 1.809 and 0.08 kept for good (0.344 ms and 1.1 KB theirs), and against the old way's 1.984: **in play the aged pass likely costs ~0.17 ms MORE than asking afresh**, its boxes the whole difference. Lead: keep the boxes longer than a calm pass's gap (their events already measure them again). **Fixed (the user's OK):** the aged passes keep their boxes 5 s (tickTables.BOX_AGE_STILL; mouse moves still 0.5 s; ns.perfOld.boxAgeStill), test hoverbox.lua (+3: 10 aged passes a second apart measure 8 boxes against 40, every answer right, a buff under the parked cursor caught at once). qd42c (12/12 PASS): every box measured again 39.0 a pass, 2.250 ms against 1.539 kept (0.711 theirs); kept 5 s at a pass a second ~1.681 ms against the old way's 1.971 (worked out from both ends: the bench can't age them). So ~0.29 ms saved a calm pass, not ~0.17 lost |
| 2026-12-04 | 48. The two left from row 47 (runs qe8a8, qeb73, qd592; Forever, Westfall, CineMode). a. The session's worst frame (PeakTime 63.6 ms in the user's screenshot): 34.9 ms 34 s after a /reload and 71.1 ms 12 s after one, nothing played yet: the load's (Addon startup profiling session). b. A pull's frame, recorded from before it (perf pullframe): ours 19.6 then 12.9 ms; the five UnitNameEnemy*Name writes ~2.8 ms of the game's (must land before lockdown), their Lua 0.7-0.8 ms, update tick 3.1-4.3, CombatVision 1.2, unit frame parts 1.0: no one piece to cut. c. Found on the way: the minimap dot sweep (every 4 s while faded, Questie on) muted ~890 minimap children in one frame, 4.3-4.7 ms, with the known spots (1.1-1.4) a 5.5-7.1 ms frame each sweep | cursor.Begin mutes cursor.BEGIN_MS (1.5 ms) a frame, the rest next frame (cursor.s set first, so End puts back whatever was muted if it's cut off); the known spots on a frame of their own; sweep pieces timed while profiling. Tests sweepbegin.lua (400 children: 3 frames, none past its share, cut off half way all back), pullframe.lua, fightstarttimers.lua; perf steps pullframe, sweepframe | no sweep frame over 5 ms; the same total (~1.1 ms a second while faded) | - | q66cf 19:36: the sweep's worst frame 1.55 ms (was 5.5-7.1), 0 frames over 5 ms of its own, 18 begin frames for ~5 sweeps (4455 children muted). Confirmed |
| 2026-12-05 | 49. /perf (recording forever-1796470038, 06:27, Forever, normal, CineMode, World, 82% fight/Calm Timer: 0.387 ms a frame, 48 KB/s, 9 frames over 5 ms). a. The update tick's second half ran ~14 times a second at ~0.53 ms: "tooltip hold" (0.039 runs a frame) ran every part each tick of a tooltip's first second for UpdateTooltip's ~0.015 ms. b. UpdatePlates (0.184 ms a call, 0.153 a frame): platesDirty, set by UNIT_FLAGS / UNIT_FACTION / UNIT_PET / GROUP_ROSTER_UPDATE of any unit, was cleared only by the filter's check, so with the plates unfiltered (a fight with every kind shown, the Calm Timer) it stayed set and every CineMode run took the whole pass. c. Detached parts walk 2.15 ms a call (worst 3.57), 3 frames over 5 ms: ~5-6 game calls a part (Usable twice, GetParent before IsIgnoringParentAlpha, Reachable again to recurse). d. Quest log walks by C_QuestLog.GetInfo (a ~30-field table an entry): Quest Vision's names 50 KB a loot (LOOT_OPENED, after each QUEST_LOG_UPDATE), the quest focus's progress scan (~15 KB, "Frames.lua timer"), its bar and done texts, two title lists; ns.QuestDone a table a call | a. Tooltip-only runs (Core.lua RestDue / OnUpdate: UpdateTooltip each tick, every part every CINE, their time carried; not with another part moving, dirty, a demo; ns.perfOld.restTooltipOnly). b. Cleared after an unfiltered whole pass (Effects.lua; ns.perfOld.platesDirtyLatch); a profiler count of what made a pass whole. c. Each part asked once, cheap answers first, its parent read only for one that ignores it (FadeDetached.lua DetachedUsable; ns.perfOld.detachedOrder); ns.DetachedWalkBench for the bench. d. Checks.lua ns.LogQuestID / ns.LogQuestTitle (GetQuestIDForLogIndex, GetTitleForQuestID; ns.perfOld.questLogInfo) in QuestMobs (kills, bars, done texts), Frames.lua's scan, Effects.lua's and TooltipParts.lua's titles; QuestDone without its table. Tests: idletick.lua (+9: tooltip hold 30 of 30 ticks, the rest 10 a second, time carried; tint, dirty, demo, perfOld every part), platefadeonly.lua (+2: in a fight, one UNIT_FLAGS, same alphas tick by tick, whole passes 263 -> 19), detachedwalk.lua (+2: same parts, game calls 3386 -> 1549 a walk, 367 -> 188 ms for 200), questlogbyid.lua (new: same names, item texts, quests moved on and titles old and new, GetInfo 0 calls, names 112.6 -> 13.0 KB, scan 62.0 -> 16.8 KB); tooltipcutmatrix's stand-in log answers by ID too; bench perf perf1205 | a ~0.020 ms a frame; b up to ~0.017 (unconfirmed: whether the run's plates were unfiltered); c ~1 ms a walk, ~1 ms off each walk's spike; d ~3.5-4 KB/s | - | qd2c7 (Forever, Stranglethorn, CineMode, 170 managed, 50 quest log entries, bench perf1205, 11/11 pass, 0 errors): c. a walk of MainActionBar (755 parts) 2.811 -> 1.668 ms (-41%), the same parts; d. a whole log by ID 0.164 -> 0.024 ms and 91.0 -> 0.00 KB, titles 0.189 -> 0.051 ms and 91.0 -> 0.00 KB, the same IDs and titles. Confirmed. a and b: offline only, the next normal recording's counts ("tick rest ran: tooltip only", "plates pass whole: ...") |
| 2026-12-05 | 50. Why the addon's figure jumps in fights (the user's question; recordings forever-1796470038 06:27 fight 0.387 ms a frame against calm 0.179-0.327; every frame over 5 ms at a fight's start, its end, or the Calm Timer's end). a. A fight's first frame (7-9 ms): each frame shown only out of a fight starts fading out, and each first step below 1 ran its detached parts walk inline (~1 ms). b. Entering combat's card drawn in that frame too (CombatVision PLAYER_REGEN_DISABLED 0.8-0.9 ms). c. The Calm Timer's end: every faded frame started its fade out in one pass, a 9.0 ms call (fading 3.9, SetEntryAlpha 1.9). d. A fight's end laid ~120 action buttons' flashes out again in its frame (a new closure and two names each), then again a second on. Not named: the update tick's own 1.8 ms in a fight's end frame; "Unit frame parts events" 0.7-0.9 ms in a fight's start/end frames with no event | a. A first step at 0.9 or over walks from the next frame (FadeDetached.lua ns.DETACHED_LATER_FROM; ns.perfOld.detachedNow). b. The card picked in the event (who you fight read before the lockdown), drawn the next frame, none if the fight ended between (ns.CardFightStart; ns.perfOld.fightCardNow). c. At most ns.FADE_OUT_BATCH (40) fades out from full start a pass, whole groups (Frames.lua tickTables.FadeOutHeld; ns.perfOld.fadeBatch); fades in never wait. d. A pinned flash left be, names built once, a fight's end only the second's (ns.PinButtonFlashes; ns.perfOld.flashPin). Timers: "tick: rest due / calm checks / effect rows asked / pace and mouse probe" (Core.lua), "Unit frame parts: <event>" (Frames.lua). Tests: detachedwalk.lua (+4: nothing walked in a 0.97 step's frame, the same parts the next, old in the frame, straight to 0 at once), fightcardlater.lua (new: none in the fight's frame, the same card the next, mob and player, none when the fight ends first, old in the frame), fadebatch.lua (new, bench with saved settings: 168 frames down at once, old 168 in one pass, new 70/40/40/18, no group split, same end alphas), flashpin.lua (new: 0 laid out again when pinned, 0 in the fight's end frame, the 2 moved pinned a second on, old 12 in the frame, 0 KB a look); fadecheap, framesdirty (same alphas old/new), pvpcard*, detachedreleasematrix pass; bench perf flashpin | a ~1 ms and b ~0.8 ms off a fight's first frame; a ~1 ms and c ~2.6 ms off the Calm Timer's end frame (9.0 -> ~5.4); d ~0.2-0.4 ms off a fight's end frame (not measured). Steady cost unchanged | - | q0b0c (Forever, Ashenvale, CineMode, 170 managed, 86 fps, perf pullframe: one mob, 45 s recorded from before the pull, forever-1796516752): the fight's first frame, the game's figure 3.8 ms (before 6.6 and 5.8 in 06:27, one fight each), no walk and no CombatVision row in it; Detached parts walk 0.017 ms a call, worst 0.20 (was 2.15, worst 3.57; today's split counts too); its end frame 3.5 (before 4.7, 4.0). The unknowns: "Unit frame parts" on the first frame is UNIT_TARGET (0.94 ms, the mob turning to you), PLAYER_TARGET_CHANGED 0.82 a call; the tick's own time 0.6 ms that frame, "tick: pace and mouse probe" worst 1.5 ms. The Calm Timer's end fell after the 45 s: c proven offline only. d: flashpin's old half didn't run (a pcall across the bench's wait), requeued q95ff: a look over all pinned 0.460 ms against laying them out again 0.485 (0 KB both: the closure and names are gone either way), so the anchor check itself saves ~5%; d's saving is the ~0.46-0.49 ms gone from the fight's end frame (the look still runs a second on) |
| 2026-12-05 | 51. The fight's first frame after row 50 (q0b0c: the game's 3.8 ms; ours 8.6 with the update tick 4.4). a. The second half ran in it: a tick left from the frame before saw "fight changed" (cooldown icons 0.6 ms, plates pass 0.45, combat rows' warm-up). b. "Unit frame parts" there was UNIT_TARGET (the mob turning to you), a whole apply of every unit frame's parts, 0.94 ms; PLAYER_TARGET_CHANGED 0.82 a call. c. A "Frames.lua timer" of 1.6 ms in the fight's end frame, unnamed | a. The second half waits the frame the fight is first seen, runs the next with its time kept (Core.lua idleTick.RestDue rest.fightSeenAt; ns.perfOld.restFightNow); the fight's end still at once. b. UNIT_TARGET's apply on the next frame, once however many come in a frame, none if a whole apply ran since (Frames.lua FRAMES.partsSoonAt / FRAMES.applies; ns.perfOld.partsTargetNow); hidden parts stay hidden meanwhile by the hide hook. A partial apply (the target-of-target frames alone) was the plan, dropped: the apply wipes FRAMES.ruled and works FRAMES.dynamic out from every frame. c. The fight's end apply named "Unit frame parts: after a fight, next frame". Dropped from the plan: the second half every 0.25 s in fights: "its 0.1 s" runs were ~5 a second in the 06:27 fight, so ~0.01 ms a frame, not the 0.06 the dig said. Tests: idletick.lua (+6: waits the first frame, runs the next with both frames' time, its own pace after, old at once, the end at once; the old "a fight's start: at once" check now waits a frame), unitpartstarget.lua (new: none in the frame, one the next for 1 or 3, none after a target change in the same frame, old one each at once, the fight's end as before); heldpartsmatrix (16), heldpartsletgo, tickrestmatrix (its 3 gamepad speed watch fails are the same on HEAD d93fd2d9), fightcardlater, flashpin, detachedwalk, fadebatch pass. fadecheap's "Show just that quest" fails one pass (tracker 0.333 against 0.167 at 1154.352) with every row 50/51 switch off too: not these; saved settings or ab87adab | a ~1-1.5 ms and b ~0.94 ms off a fight's first frame (b moves to the next frame, or goes if a target change applies first) | - | qf05a (Forever, Ashenvale, CineMode, pullframe, one mob, forever-1796520336): the fight's first frame ours 7.1 ms (q0b0c 8.6, 06:27 9.4 / 7.4), the game's 5.1 (q0b0c 3.8, 06:27 6.6 / 5.8: one fight each, the game's figure swings); left in it: the combat list 0.8 + rows ~0.6, Core events 0.5, QuestMobs UNIT_SPELLCAST_SENT 0.3; no second half, no unit parts, no card (CombatVision PLAYER_REGEN_DISABLED 0.14 ms, its card the next frame as "CombatVision.lua timer" 1.13). UNIT_TARGET's apply the next frame 0.78 ms. The fight's end: "after a fight, next frame" 0.86 ms was q0b0c's unnamed timer; the end frame itself (game 6.0) still holds the second half ("fight changed": WarmCombatShown 0.7, UpdateReadyOnly 0.7), Leaving combat's card drawn in it (CombatVision PLAYER_REGEN_ENABLED 0.64) and DamageVision's loop 0.4. Leads: the same two for the fight's end. Whole recording 0.224 ms a frame (q0b0c 0.416; different fight lengths) |
| 2026-12-05 | 52. The fight's end frame after row 51 (qf05a: the game's 6.0 ms). a. The second half ran in it ("fight changed": WarmCombatShown 0.7, UpdateReadyOnly 0.7). b. Leaving combat's card drawn in it (CombatVision PLAYER_REGEN_ENABLED 0.64) | a. The second half waits the fight's end frame too, runs the next (Core.lua idleTick.RestDue rest.fightSeenAt/fightSeenFor, a fight off and on before a run waits anew; ns.perfOld.restFightEndNow). b. ns.CardFightEnd: picked in the end frame, drawn the next; a new fight before it drops it (ns.perfOld.fightCardEndNow). Tests: idletick, fightcardlater | ~1.4 + ~0.6 ms off the end frame, moved to the next | - | q93db (Forever, Stonetalon, CineMode, pullframe, one mob, forever-1796521127): the end frame not among the frames over 5 ms (qf05a: the game's 6.0); CombatVision PLAYER_REGEN_ENABLED 0.64 -> 0.011 ms; counts "a fight's end frame, the next" 1. The frame after (32.1 s) holds the moved work: ours 5.6 ms (update tick 4.0, Leaving combat's card 0.8, unit parts after a fight 0.7), the game's 0.9. The fight's start frame this run: ours 9.0, the game's 7.2 (qf05a 7.1 / 5.1; a cat form shift and "Enemies in yd fade" 1.2, plate parts 0.9 in it this time: one fight, different mob). New lead: Minimap sweep 21.4 ms in one frame 2.5 s into the fight ("a dot a quest's?" 16.8, "name a dot" 4.2). Whole recording 0.285 ms a frame |
| 2026-12-06 | 53. The plate parts keeper ran every frame while any plate part was held, polled or not (perf restloops q265b, Forever, Ashenvale, 9 plates: CineMode off 18 parts held, all a plate look's hidden level (kept hidden out of CineMode by design, the user 2026-12-06), 0 polled, 0.005 ms a frame and 0.8 KB/s for a 0.5 s sweep's timing; CineMode on 42 held, 8 polled threat glows, 0.015 ms) | The 0.5 s sweep on a game timer (ns.FeatureLoop every SWEEP, "Plate parts sweep"), asleep between; the update loop only while a part is polled (threat glows, a cast bar the game fades itself), off at its next frame once none is; ApplyPlate's Sync wakes the timer only when its on/off changes (Plates/PlateParts.lua; ns.perfOld.keeperTimer: the old loop). Tests platekeeper.lua (+11: no loop with nothing polled, one wake then none on repeat Syncs, the sweep puts back the same parts, a glow starts the loop and its let go stops it, nothing held stops the timer, old way on), plateorphanmatrix.lua on SweepNow (4 cells as pinned); perf restloops verdict: the loop runs only with a part polled | CineMode off with only hidden levels: ~0.005 ms a frame; CineMode on with threat glows: the poll as before, the sweep's frame counting gone | - | **q8ac9 (Forever, Ashenvale, 3 plates, 91 fps): CineMode off, 6 Level parts held, 0 polled: the keeper's loop off (was every frame), the sweep 0.001 ms a frame at 2 a second, all our loops but the tick 0.009 ms; CineMode on, 22 held, 4 polled: the loop every frame 0.011 ms, 0 KB/s. Every keeper verdict PASS, 0 errors. Confirmed** |
| 2026-12-06 | 54. Cameras on cost more (the user's report; /perf audit, no camera-on recording on current code: the last, 2026-11-30's "run", older code). Every camera SetCVar costs the game ~0.7 ms (row 12), and each of ours woke the update tick's second half, the director, the Shoulder Cam's self select and its resting driver. a. The Shoulder Cam's talk and target turns wrote their two strengths nearly every frame of a 3 s ease (3 decimals: ~360 writes a turn). b. Camera scripts' turn speeds at every 5%, tiny near the bottom (run camera ~24 writes a second offline). c. Quest Cam's zoom ease back: a write every frame (~120). d. Chat Cam's debug log on by default: bubble frame walks 4 times a second, plates every second, up to 40000 saved lines | a. ns.ShoulderTurnStrength: 20 steps, 0 and 1 exact (ShoulderCam.lua; ns.perfOld.shoulderTurnSteps). b. Past 5% AND at least 1 (CameraScripts.lua StepMove; .scriptMinStep). c. Past a 15% step (QuestCam.lua StepZoomRelease; .questZoomRelease). d. Off unless /cine chatcam debug (chatCamDebugOn; a saved log let go of). e. ns.IsOwnCameraWrite (Core.lua): a CVAR_UPDATE whose setting still holds what we last wrote wakes none of the four (Core.lua watch, Director.lua sleepEvents, ShoulderCam.lua self select and resting driver; .ownCameraWake). Card Tools/audits/2026-12-06-camera-writes.md; test Tools/offline/camwrites.lua (offline play: run 23.9 -> 17.5 writes a second, walk 16.3 -> 10.8; a turn 175 -> 21 writes a setting; ease back 119 -> 23); shoulderdrivematrix re-pinned (4 turn cells, 0.05 steps); bench /cine debug perf camwrites | a. up to ~1 ms a frame during a Shoulder Cam turn if a strength write costs what a speed write does (not measured); b. ~0.04-0.07 ms a frame while a script plays; c. ~55 ms a quest window; d. ~10-25 KB/s while talking (estimate); e. ~0.05-0.08 ms a frame standing with a camera at work | - | **q0b21 (Forever, Stonetalon, CineMode, Shoulder Cam on, 97 fps, /cine debug perf camwrites, 2/2 PASS, 0 errors): one write 1.03 ms (turn speed as someone else's; 0.51 as ours, so ~0.5 ms of it was our own listeners inside SetCVar), zoom speed 0.43 / 0.40, a Shoulder Cam turn strength 0.47 / 0.46 (a. ~360 -> 42 writes a turn: ~0.15 s saved a turn, ~0.5 ms a frame over its 3 s). Run camera 12 s old -> new: speed writes 37.6 -> 28.2 a second, ours 0.674 -> 0.623 ms a frame, the tick's second half 10.7 -> 5.5 runs a second (CVAR_UPDATE wakes 14.8 -> 0.2/s), the Shoulder Cam driver's "a setting" wakes 7.9 -> 0.1/s. Left: the director's guard awake every frame while a script plays ("script" 92/s, row 49's lead (1)); the window's every-addon Lua memory figure 42 -> 125 KB/s with 998 -> 33 collection steps seen: not comparable, not known** |
| 2026-12-06 | 55. Row 54's lead: the camera director's guard awake every frame while a camera script plays (q0b21: "director awake: script" 92 a second); its every-frame look between steps was only ns.UpdateMouseSteer | Rests while a script plays unless mouselooking or steering ("script steering"; mouselook's start, the left button and the auto-run keys rouse it already); at rest its steps at StepWait's pace, as awake (Camera/Director.lua RestNo, Sleep; ns.perfOld.directorScriptRest). Test camerarestmatrix.lua 18 (+6: a script 3 s, guard 180 -> 23 runs, decisions 12 = 12; mouselook awake on its first frame and while held, rests after); bench perf camwrites, a third window (only the guard old) | ~0.02-0.03 ms a frame while a script plays | - | **qdd97 (Forever, Desolace, CineMode, Shoulder Cam on, 4/4 PASS, 0 errors), run camera 12 s, guard awake -> resting: 107.9 -> 0.5 runs a second, 0.0437 -> 0.0007 ms a frame, decisions 3.9 -> 4.0 a second. Confirmed. Our whole figure 0.438 -> 0.511 ms a frame in those two windows, with speed writes 24.5 -> 30.6 a second (the sway's writes vary window to window: old-all 34.1): not explained by the guard, not known. A write's cost here 0.38-0.41 ms, every kind, ours or not (q0b21's 1.03 for a turn speed as someone else's not seen again: not known)** |
| 2026-12-06 | 56. /perf audit of the plates and the plate parts keeper (the user: "costs too much"; replay bench calibrate-streetwalk-forever, a busy street walked, 40 plates, 13 added a second; the last 40-plate recording, 11-30 15:31, predates rows 44-53). a. The keeper's update loop every frame while a threat glow was held (0.011 ms, q8ac9), though the game sets a glow's alpha only by its fade animations (Forever's Blizzard_NamePlates.xml: 2 s in or out, the 0.5 s flash). b. A removal walked every name text for the plate's, and let go of parts by asking IsForbidden and InCombatLockdown of every field (~390 game calls a second walking). c. ns.RuleFacts' SetTargetWords and its callers read InCombatLockdown + UnitAffectingCombat again in one call. d. PlateKind asked up to 4 times and your plate twice in one PlateAlphas call. e. Bug: a unit frame moved to another plate (Forever's unit frames are pooled apart) laid out its first plate, the right one a frame late. f. Bench: hook setup counted as Cinematic's garbage (the layout's 223 KB/s walking was 40 new plate frames, 0 KB for reused ones); C_RecentAllies / UnitIsInMyGuild stubs answered yes (Emote Vision's 1,220 reads a second) | a. Forever: a glow polled for 2.3 s from CompactUnitFrame_UpdateAggroHighlight / _UpdateAggroFlash (hooked) or its first hold mid-fade; else the 0.5 s sweep (Plates/PlateParts.lua GlowStarted, OpenGlow; .glowPoll). b. LetGo: held asked first, the reach only for a held one (.letGo); the text by ns.plateTextOf, every text walked only after two claims on one plate (.textWalk). c. The caller's read handed down, ns.RuleFacts(inCombat, fightRead) (Frames.lua; .fightRead). d. kindMemo for the call (Effects.lua MemoKind, MemoPersonal; .kindMemo). e. The UpdateAnchors hook lays out unitFrame.namePlateFrame; the arrival and each apply update track (Plates/PlateLayout.lua; .layoutOwner). f. Tools/sim/blizzard/scripts.lua Settle; bench.lua stubs false. Tests: platekeeper.lua (+13), platepool.lua (+4), platereads.lua (new, 21), platelayout.lua (+2, old way shows the bug); plate matrices (orphan, calm plates, far names, hover) 0 cells changed; perf restloops verdict on parts due now; bench /cine debug perf platereads | Replay, the calls into the game the same: walking reads 3,799 -> 2,717 a second (Update tick 2,254 -> 1,530, plate parts events 344 -> 156, frame reads 290 -> 102), standing 1,542 -> 1,092; ms a frame estimate flat (-0.002 walking, +0.039 standing: the estimate's own swing, +0.054 between two runs of the same code this session). In game: a. ~0.011 ms a frame with glows held, none fading; c-d unknown ms (a read's in-game cost not measured) | - | **q5d6d (Forever, Stormwind, CineMode, 40 plates, standing, 2/2 PASS, 0 errors): us 0.2028 -> 0.1969 ms a frame (old/new 10 s windows, noise not ruled out), update tick 0.1144 -> 0.1127. Not exercised: no threat glow held (0 polled, the keeper's loop 0% of frames both ways: a. unproven in game), few removals standing (b). The step now logs that as NOT EXERCISED, not a PASS. Still to measure: a fight among plates (a), walking through them (b). q3a80 (Forever, Stormwind, 40 plates, 25 fps, the Threat row off for the step): keeper loop old 0.0196 ms on 99% of frames (8 glows), new 0.0143 ms on 100% (4 glows), FAIL: the game calls CompactUnitFrame_UpdateAggroHighlight/Flash from UpdateAll on every plate refresh, so the hook kept a window open; fixed: a window opens only while one of the glow's fades plays (GlowFading), platekeeper.lua pins it. q38de (Ironforge, 40 plates, 3/3 PASS but not a real comparison): the new window's 24 held glows were still polled every frame, kept from the old window (a held part keeps the kind it was held with), so both windows ran the old way (loop 100%, 0.035 ms; us 0.41 -> 0.22, update tick 0.20 -> 0.10: not the keeper). The step now re-marks held glows per window and fails if the new one has a part polled every frame. So q3a80's FAIL may have had this cause too (not known). q1346 (Ironforge, 40 plates, 12 glows held, 4/4 PASS, 0 errors): keeper loop old 0.0203 ms on 100% of frames -> new 0.0000 on 0%; the glow hook called 4 times on held glows, 0 windows opened (no fade playing); us 0.2568 -> 0.2110 ms a frame, update tick 0.1419 -> 0.1212 (one window each, noise not ruled out). Committed 8efa0c18. qddbd (plateglowfight, Desolace, solo, 2/2 PASS, 0 errors): glows held on all 1615 frames (up to 12), keeper loop 0% of them (before: 100%, q8ac9), 0 ms; no glow off ours (longest 0.00 s); but no window opened and the held glows sat at alpha 0: no fade seen, the window itself unproven. The step now counts frames a held glow's fade plays and the hook's opens (its kept.OpenGlow wrap missed them), NOT EXERCISED when none fades. q997f (Desolace, solo, 2 mobs): the same, 0 frames fading. Why, from Forever's source: a plate's threat highlight shows only in a party (GetAggroHighlightThreatSituation: nil when UnitInParty is false) and the flash only when your tanking flips against your role, so solo play fades none. platereads now forces one plate's fades through the game's own functions (explicitThreatSituation / explicitAggroFlash, as its options preview): q1dc8 held no glow (Stormwind; the step turned off only PartThreat, now every kind's Threat row). q1eeb (Stormwind, 40 plates, 13/13 PASS, 0 errors, 0 blocked): forced fade in, fade out and flash each opened a window, the loop on every frame the fade played (46/46, 53/53, 11/11), our alpha never off the glow, the loop off once the window was over (0 of 50, 54, 31 frames); keeper loop 0.0148 ms on 100% of frames -> 0 on 0% standing; us 0.6389 -> 0.5362 ms a frame (one window each). The glow window proven. Still to measure: walking through plates (b)** |
| 2026-12-06 | 57. CPU jumps moving, jumping and turning in a city, and turning feels stuttery (the user, recording 08:52: CineMode, 40 plates, 0.77 ms a frame, 46 of 5759 frames over 5 ms, readout 1.3% standing -> 3-5% moving) | a. Enemies in yd fade keeps its enemy list from the plate events (ns.plates.NearKind; a plate come worked out alone, gone taken out; only an enemy one wakes it; ns.perfOld.nearEvents). b. Plates wake the main tick only when the plates pass takes them (ns.plates.WakeFor, kept a frame; ns.perfOld.plateTickWake). c. The frames pass's hover answers aged the probe's way with the mouse moved over the same frame (ns.perfOld.hoverMoved). d. The rules' moving fact read only when a rule names moving/auto-run/RP walk (ns.perfOld.movingFact). e. UpdateCVars re-decides at once on ns.factsGen or ns.settingsStamp, else every 2 s with slow checks (was 0.5; ns.perfOld.cvarsSlow). f. The Profiler's samples marked by what you did (standing/moving/turning/jumping), analyze.py reports by it and the worst seconds with times. Tests: nearlistmatrix.lua (churn phase, old=events), simturnchurn.lua (plate wakes; SIM_OLD=1), hoverbox.lua (moved over the same frame, 377 moves 0 wrong), movingfact.lua, cvarsrest.lua, profilerreadout.lua | about 0.06-0.13 ms a frame (8-17%), garbage 37 -> ~17 KB/s, frames over 5 ms down ~20-45% (guess). Turning replay: tick woken by plates 2.85 -> 0.91 a second, the near fade's whole plate list 7.85 -> 0.02 a second | - | /cine debug perf city1206 q042f (Forever, Stormwind, 40 plates, 25-33 fps, turning: 47-83 plates came or went a second): the near fade's whole plate list 14.1 -> 0 a second, the main tick woken by a plate 10.1 -> 0.6, the name settings re-decided 1.8 -> 0.4. Our ms a frame NOT shown either way: 2.5 s windows swing more than the fix (new 1.11/1.31 vs old 0.98/0.93; with pretend steps new 0.74 vs old 1.31), and plate churn differed by window. Still 0.37 ms a frame; turning ~0.25 ms per plate that comes or goes, mostly in code these fixes didn't touch: the next lead. Moving fact not judged in game (no stamp moves either way; offline movingfact.lua). Profiler marks right (turning 2, still 0, your step 1 and jump 4) |
| 2026-12-06 | 58. Row 57's lead: turning in a city still ~0.8 ms a frame over standing (q042f: ~0.25 ms a plate come or gone). Replay of the q38ed turn with your settings, the bench's plate removal fixed first (Tools/sim/bench.lua: Forever's driver clears the unit and releases the unit frame before our REMOVED, Blizzard_NamePlates.lua OnNamePlateRemoved; the bench fired it with both set, ~0.04 ms a removal the game never pays: estimate 0.76 -> 0.67) | a. The tick's frames fades stepped alone (pace.fadeStep, Core.lua OnUpdate): only fade-only frames moving (the minimap's quest giver reveal fading in and out as givers turn into view, 24% of frames) held the whole tick every frame; the rest now waits its CINE (ns.perfOld.fadeStep). b. Duel Vision's scan due woke the plates pass on every plate (6.3 a second): now only a player in a fight coming (or the game won't say), a plate going only with a duel shown (duelWake). c. The elite words then took its place (0.41 a frame): only an elite enemy's plate coming, a plate going only with an elite counted near, ns.ElitesNearAny (eliteWake). d. One plate list for the three quest icon looks, timers kept together (questLooksApart). e. A new plate's reads: Duel Vision's name only with a duel kept, the target check once a PlateAlphas call (kindMemo.Target), Emote Vision's GUID once a plate and yours kept, the fight after who (plateReads), Card Moments rare first (plateReads). f. The fight read once a tick run (idleTick.Fight, fightOnce). Tests: simturnchurn.lua (both ways, SIM_OLD=1 / SIM_OLD_ONLY=<switch>; the wake rules asked straight), Dev/PerfTest.lua city1206 (round-2 counts) | turn replay (compare.py, my files at HEAD vs now): 1.26 -> 1.12 ms a frame (-0.14, 11%), game reads 4368 -> 4014 a second; standing still unchanged (0.176 -> 0.181). simturnchurn old vs new: Duel Vision wakes 6.3 -> 0.9 a second, plate lists 10.5 -> 2.3, whole plates passes 2.5 -> 1.9, the tick's whole body 9.4 -> 7.5, UnitGUID 99 -> 68, UnitName 65 -> 36. Calls into the game: SetAlpha 85.4 -> 87.3 a second from the fade step alone (finer steps; each fade the same length, minimap) | (this commit) | q21d4 (in game, Stormwind, ~44 plates come or gone a second, new vs old ways same run): turning 1.30 vs 1.86 ms a frame us (-0.56), with pretend steps 1.27 vs 2.85; plates pass whole runs 0.98 vs 2.59 a second (woken by a plate 1.96 vs 15.56: the elite words woke 11.6-21.8 a second the old way, 0 new); tick body 5.5/6.6 vs 8.8/10.0 a second. Noise: 2.5 s windows at ~20 fps (q qe640 same code read +0.08) |
| 2026-12-07 | 59. The camera director's guard still awake on 0.73 of the frames (forever-2026-12-07-1153, normal, CineMode, 36% fight: 0.038 ms a frame, 0.052 a run; awake "not quiet" 0.310, "mouse on the camera" 0.231, "fight" 0.183; row 185's lead (1)-(2)). The user: "it should be event-based" | Rests in all three (Camera/Director.lua RestNo; ns.perfOld.directorBusyRest: awake as before). Not quiet: none of ns.Pace's busy reasons is a scene input without a wake (fades, settle, tooltip, modifier, chat typing never read; taxi, death, fight start wake already); Chat Cam's conversation start/end now wakes it (ChatCam.lua). Fight: timer steps TICK apart (Sleep), UNIT_FLAGS(player) rouses it. Mouse held: ns.GetLastCameraInput reads the hold as asked, the buttons' Stop hooks and mouselook's end stamp the let-go (Camera.lua ns.CameraHeldLetGo; ns.cameraHeldSeen). Also: TICK and the step wait count a millisecond short (0.1 s timer steps summed to 0.0999 and decided every other step). Test camerarestmatrix.lua (+12: grab rests and stamps its let-go, mouselook the same, busy pace 3 s 167 -> 4 guard runs, fight 3 s 180 -> 30 runs with decisions 30 = 30, UNIT_FLAGS decided frame 1); scriptwatchermatrix.lua's mouse stubs set false (the loader's "stub" counted as a held mouse once a script's input read asks for the hold) | guard 0.038 -> ~0.008-0.012 ms a frame; ns.Pace's fresh work (~0.017) moves to "tick: pace and mouse probe" on frames the tick runs (up to +0.010); net ~0.016-0.030 ms a frame | uncommitted | **forever-2026-12-07-1233 (normal, CineMode, 98% fight or Calm Timer vs 36%: not the same mix): no "director awake" frames at all (was 0.73 a frame). Guard on its frame 0.038 -> 0.0054 ms a frame (0.73 -> 0.03 runs); but its timer steps ("Camera/Director.lua timer", the guard inside it) 0.0031 -> 0.0203 (0.11 a frame, ~9.5 a second: the fight's TICK steps). Both together 0.041 -> 0.026 ms a frame. Each step that runs now decides (0.079 decisions a frame on the timer, ~0.2 ms each: ns.DecideScene ~0.12 of it); ActiveEvent/MenuWindowOpen/NPCWindowOpen are ~5 calls a decision, inside the decision (not the held-mouse path, as guessed). "tick: pace and mouse probe" 0.0208 -> 0.0249 (+0.004, within the expected +0.010). Ours 0.309 -> 0.449 ms a frame overall, the Update tick 0.171 -> 0.267: the fight mix, not this change (not separated). Lead: a fight's TICK decisions, 0.2 ms each 10 a second, with no change to see** |
| 2026-12-07 | 60. Row 59's lead: in a fight the guard's timer steps TICK apart re-decided ~9.5 a second, ~0.2 ms each ("Camera/Director.lua timer" 0.0203 ms a frame, forever-2026-12-07-1233, 98% fight) | A fight standing still steps REST_STEP apart, as at rest (Director.lua Sleep; ns.perfOld.directorFightTick: TICK). No camera starts on a fight (CameraRows.lua's triggers); what starts in one has a wake. What the TICK steps kept fresh, lastCombatAt for the Calm Timer's cameras, is stamped by the first decision out of a fight (Camera.lua ns.DecideScene, ns.decideFightSeen), which PLAYER_REGEN_ENABLED / UNIT_FLAGS bring at once. A CPU recording counts "director: camera changed on a tick (fight)" / "(...)" (a camera only a slow step saw). Test camerarestmatrix.lua: fight 3 s awake 180/30, TICK steps 30/30, new 3/3 (guard runs/decisions); the Calm Timer from the fight's end both ways (not over at 1.9 s, over at 2.1; without the stamp the new way was over at 1.9: checked by switching it off) | timer row 0.0203 -> ~0.002 ms a frame in fights: ~0.018 | uncommitted | **Replay bench (calibrate-quest-forever, your saved settings, frozen copies differing only in Camera/Director.lua, Camera.lua, ChatCam.lua; the bench is deterministic: the same copy twice gives identical output): guard 84.1 -> 4.4 runs a second, 262 -> 17 reads; Update tick 273 -> 387 reads (ns.Pace moved); garbage 36.5 -> 35.9 KB/s; the game's work for our calls 5.037 -> 5.033 ms a second. Calls into the game differ by under 0.2% (SetAlpha 375.2 -> 374.7 a second), from two jobs, both timing: (1) the Shoulder Cam's CVAR_UPDATE handler 0.332 -> 0.365 changes a second (~4 in 2 min): set by WHEN the director decides (the old guard awake every frame with only the 1 ms tick slack changed moves it 0.332 <-> 0.365; neither the lazy input read, the input hooks, the fight step nor ns.Pace's cadence does); how a decision's timing reaches that handler is not traced. No camera changed in the recording either way (DIRLOG: nil -> nil throughout); decisions 514 tick + 30 active (old) vs 197 tick + 39 active (new). (2) Minimap sweep: due 0.099 -> 0.083 changes a second (~2 in 2 min): ns.Pace's throttled reads (the cursor every 0.06 s) now land on the update tick's frames, not every frame; calling ns.Pace every frame again puts it back (0.099). Not changed: that call is the cost removed. The 1 ms slack now applies only to the rest timer's steps (timerSlack), so the guard awake decides exactly as before** |
| 2026-12-07 | 61. The guard awake every frame beside the orbit while a camera of ours plays (RestNo's "orbit awake"), though the orbit steps the director every frame itself (ns.UpdateOrbit: ns.UpdateMouseSteer, then ns.DirectorStep) | Rests then, a step a second on its timer standing by (Director.lua RestNo, Sleep; not while suspended: the orbit's Step returns early); the orbit falling asleep rouses it at once (Camera.lua -> ns.DirectorOrbitSlept). ns.perfOld.directorOrbitRest: awake beside it, as before. Test camerarestmatrix.lua 20 (the AFK camera in CineMode, 3 s: guard 181 -> 3 runs, decisions 25 = 25; the orbit asleep at frame 136 rouses it once, resting after) | measured q-run qe3b5 (perf orbitguard, Forever, 3 x 4 s old/new, the orbit's own AFK camera): guard 96.3 -> 0.3 runs a second, 0.107 -> 0.002 ms a frame with its timer, decisions 9.6 -> 9.5 a second. Players' own cameras (AFK, cozy, vista, fish, tele, walk, run, flight, death) play as camera scripts, which leave the orbit asleep (ns.OrbitQuiet; run q4345): the test turns built-in scripts off (dev only) to reach it; in play this is the fly-by and other code-run orbit cases only | uncommitted | - |
| 2026-12-07 | 62. Row 60's fight steps a second still ran all fight, and walking in one stepped WALK_STEP (0.1 s) apart, though no camera can start in a fight (the orbit's want needs no InCombatLockdown, Camera.lua; scripts refuse, CameraScripts.lua) | A fight past its first FIGHT_SETTLE = 3 s steps FIGHT_STEP = 5 s apart, walking or not; no standing-still due step in one (Director.lua Sleep). The first 3 s keep REST_STEP: the quest camera a fight ends goes on its next step. ns.perfOld.directorFightRest: as before. Replay bench first (bench.lua prints every "director:" count now): calibrate-quest-forever (15% fight) and calibrate-pool-forever (22%): "director: camera changed on a tick" 0 in both. Test camerarestmatrix.lua 19: 12 s of a fight 3 decisions; a fight's first 3 s 3, the 5 s after 2; walking 4 s in one 40 -> 0; dying mid-fight decided on its first frame; the Calm Timer from the fight's end unchanged | guard runs on the bench: quest 4.0 -> 3.0 a second, pool 5.9 -> 4.8; in a fight ~0.2 ms a decision (row 60): ~0.2 ms a second standing, ~2 ms a second walking in one (10 a second before). Calls into the game 0.1-0.3% apart (SetAlpha, SetShown...): the update tick takes ns.Pace's throttled reads at other moments (its reads 390.9 -> 385.6 a second), hover and fade work a frame apart; no camera decision differs | uncommitted | - |
| 2026-12-08 | 63. /perf forever-2026-12-07-1233: "Minimap sweep: a dot a quest's?" 26.5 ms in one fight frame (hidden: no timer below it). cursor.QuestWidths rebuilt every quest's title and objective lines after each quest log read (a kill moves it); each text not measured yet is a tooltip drawn (~0.4 ms, not measured in game), ~60 on a first build. A point ran in the fight: the pretend mouse's NotReady asked only InCombatLockdown, which comes a moment after UnitAffectingCombat | UI/NodeSweep.lua: (1) in a fight the list as the fight found it, nothing read or measured; (2) out of fights at most cursor.QUEST_MEASURES = 3 new texts a call, the texts gathered once per log read, the list in use kept till the new one is whole; (3) built ahead a second after the log/group changes or a fight ends (WarmQuestWidths, C_Timer steps), only once a dot has asked this session; NotReady also asks UnitAffectingCombat. ns.perfOld.questWidths / .sweepLockdownOnly: as before. Test dotquest.lua: 32 texts built 3 a step, a fight measures 0 and waits, its end measures the 1 changed line, a burst of updates one timer; 11 minimap offline tests pass | worst call ~26 ms -> ~1.3 ms (3 x ~0.4); average unchanged (0.1 calls a second) | uncommitted | - |
| 2026-12-09 | 64. Row 54a undone: the Shoulder Cam's talk and target turns in 20 strength steps stuttered in game (a player's report: the turn to an NPC "stutter steps very badly" from the update, gone on rolling back to v2.1.41; reproduced with no other addon). The game's focus follows the strength ~0.1-0.2 s behind (the "ramp" map run, 2026-11-11, Tools/shoulder-test-plan.md), so a step is a 0.2 s snap, not a change of pace as row 54 took it | ns.ShoulderTurnStrength back to the smooth curve (Camera/ShoulderCam.lua; ns.perfOld.shoulderTurnSteps gone). shoulderdrivematrix's 4 turn cells re-pinned to the curve (the values before 2026-12-06), with the user's OK; camwrites.lua check 1 now fails on steps (no frame moves it more than the curve does) | costs back row 54a's saving: ~360 -> ~42 writes a turn undone, ~0.5 ms a frame over a 3 s turn's ease (q0b21's 0.47 ms a write), only while a turn eases | - | not yet seen in game: a turn to a vendor should glide, Forever and retail |
| 2026-12-09 | 65. The camera director's guard still woke for nothing: a 1 s REST_STEP standing still, WALK_STEP/1 s timers walking, 1 s / 5 s in fights, a 1 s backup while the orbit's awake, and every frame with a gamepad on (the stick read) | Events and one-shot timers (Camera/Director.lua): no timer walking, in fights or for the orbit (every stop calls ns.DirectorOrbitSlept); the stick's change rouses it (Camera.lua PadState); its rest sums only what can change unannounced: rule words by the frames pass's lists (position 0.5 s while moving, target 0.5 s with one, weather 5 s outdoors, time of day one step at its next change, the rest 1 s as before), a trigger's wait/cooldown end, the travel Wait's end, the quest camera's and skyriding's states (1 s). A rule word's event (Frames.lua's facts watches) wakes it only when a rule names a word it can change; a decision now and once settled, a step a second at most in a stream. Each in ns.perfOld (directorWalkTimer, directorFightTimer, directorOrbitBackup, directorPadAwake, directorRestPoll). Tests: camerarestmatrix.lua (old vs new, every wake path, the whole scene; burst, stream, place-only, casting cases); kit tests eventdirector / eventdirectorpad | ~0.003 ms a frame standing still, ~0.025 walking, up to ~0.04-0.1 with a gamepad | - | In game q007e/qb130 (Forever): standing still 1.00 -> 0.00 runs/s (mouse), 75.5 -> 0.00 and 0.097 -> 0.000 ms a frame (gamepad); walking 1.00 -> 0.67 (mouse), 74.3 -> 0.33 and 0.111 -> 0.002 ms (gamepad); camera changed on a tick 0. The 16 looks while the orbit's awake: 0.006 ms a frame (left alone). Bench, 22 recordings: guard runs/s down in all (still/street/city ~1.0 -> 0-0.2, fights 2.4-2.9 -> 2.2-2.8, quest-solo 7.8 -> 7.5); calls into the game the same in 21; calibrate-range-forever +0.2 SetAlpha/s: the update tick's phase moved a frame (the director's ns.Pace() calls set its cursor-read phase; the same calls ~30 ms sooner, gone in 2 s). Confirmed |
| 2026-12-23 | Dylan.diff: with EllesmereUI loaded, Cinematic cost about 4x his other mods (SyncOwnAlphas every frame over every own-alpha frame, 84-99) | A cached own-alpha list, a secret-alpha throttle for hooked entries (0.2 s), an every-frame subset (the 8 frames EllesmereUI changes unannounced); test ownsync, offline ownalphalist | Idle Update tick 0.55 -> ~0.19 ms a frame | 971456d2, 786396df, 686ba90d | run 5 q8bde: Update tick 0.185, Cinematic 0.785 -> 0.294 ms a frame; frames on the every-frame list 84-99 -> 8; party frames found changed 2791 -> 284 a minute. Across different zones and addon sets: the right size, not exact. |
| 2026-12-23 | The 5 s rescan (BuildManagedListStep) walked UIParent's children every round | ns.ScanWalkDue gates the top-level, addon-frames and minimap-header walks on a cheap key (child counts, handled bits, managedVersion), a full walk every 12th round; card 2026-12-23-rescan-gate.md; ns.perfOld.scanGate restores the old way | The walks' ~45% of a 355 ms a minute scan | 7ea69c94 | run 11 q2cb5, one session, same 2 addons, gate off then on: scan 54.4 -> 24.4 ms a minute (55% less); top-level 33.2 -> 6.5, minimap header 4.9 -> 0.95; Update tick 0.144 -> 0.131, Cinematic 0.290 -> 0.262 ms a frame (deep). The addon-frames walk was not on in any run: unmeasured with a full addon set. |

## Open leads

- 2026-12-05 walking (the user: "How can the addon be 5-6% CPU when im just walking around?"). The readout's
  saved samples (07:36-07:41, Forever, CineMode, open world, 2-3 plates): standing 0.07-0.35 ms a frame, mostly
  ~0.2; the stretches with walking 0.3-0.9, mostly ~0.45; the settings window 0.5-1.1; its open or close a
  second of 0.8-1.7 (7 of 7: the 12% marks); lone 1.0-1.3 ms seconds in CineMode (39, 60, 97, 118, 263 s),
  cause not known (263 s lay in the recording, no frame over 9 ms near it: spread over many frames). The game's
  own rows of the street pair (calibrate-streetstill/streetwalk-forever, 12-04 19:07, Stormwind, 14 -> 29
  plates, 25 plate events a second): +0.39 ms a frame walking; the plate layout hooks UpdateControlAnchors +
  UpdateAnchors +0.12 (0.19 walking, ~70 KB/s), the director +0.13 (awake every frame: fixed after, cf4d53cc
  19:34; the bench replay on today's code: its guard on 38% of walking frames, 0.036 ms), UpdatePlates +0.03,
  Plate parts events +0.025, Plate names +0.023. Sim gap: the plate layout hooks don't run on the bench ("NO
  RUN"). Open world (2-3 plates) the plate hooks were ~0.003 in the 07:41 recording: there the walk's cost is
  not known yet; bench step perf walkreal (two plain recordings, standing and walking for real, every part and
  count by how much it grew; Tools/offline/walkreal.lua) measures it.
  Measured 2026-12-05 (qcdb4, Forever, Darkshore, CineMode, ~93 fps): standing 0.407 ms a frame (20-22 plates,
  113 KB/s) -> walking 0.317 (15 -> 4 plates, 53 KB/s). Walking is not dearer: it costs less than standing near
  20 plates. What grew walking: Update tick +0.032 (its moving/settle ticks), the director +0.010 (5.7 wakes a
  second, fixed cf4d53cc as expected), UpdateAnchors hook +0.005. What makes standing near plates 0.41 ms: not
  logged then (the step listed growth only); the step now logs each window's biggest parts and most garbage.
  Run q3c55 (Ashenvale, 3-5 plates): standing 0.260 -> walking 0.422; the rise was what walking set off: the
  run camera starting (watcher 0.037, director 0.034, Shoulder Cam driver 0.013) and the minimap fading (one
  9.65 ms frames pass: Detached parts walk 4.5 ms, ~12 KB). Fixed 2026-12-05, all four (expected):
  - FadeDetached.lua: a walk stops at a root of its own inside (Minimap inside MinimapCluster), queuing it if it
    isn't down; looked at again as the outer comes up. Each part walked once a fade, not twice: up to ~4.5 ms
    off the minimap's fade frame (Tools/offline/detachedwalk.lua: 600 -> 300 asks for 300 pins).
  - CameraScripts.lua: the zoom's speed setting sent past a 15% change, not 5% (it's a ceiling 1.3x over the
    path): an eased start 21 -> 9 writes, ~10 ms per run camera start (Tools/offline/speedwrites.lua).
  - Director.lua: a camera script playing steps the director at the walking pace, the mouse steering read every
    frame between: 60 -> ~8 steps a second (Tools/offline/directorscript.lua); 0.02-0.05 ms a frame on a long
    auto-run (estimate).
  - CameraScripts.lua TriggerNow: six locals, not a table a decision: ~1.2 KB/s walking.
  Measured 2026-12-05 run qe6ae (Ashenvale, Forever, 0112b000): zoom speed writes 25 -> 10 (cvar lines);
  Camera script watcher 0.037 -> 0.025 ms a frame (still 14.9 KB/s); the director guard awake "not quiet"
  30.5/s walking, not "script" (fix 3 not exercised here; 0.030 ms); walking 0.422 -> 0.416 in all, the minimap
  fading in the standing window this time. The minimap: 1553 parts under MinimapCluster, 1543 under Minimap,
  0 ignoring its alpha; one walk 4.4-4.6 ms. So a fade still costs one 4.4 ms walk (UpdateFrames worst 8.96):
  the 800-part cap holds only between frames (Walk's entry), not in a frame's own child loop. Open: that walk
  (resumable over frames, or the cap in the loops), the watcher's 15 KB/s, the guard's "not quiet" walking,
  minimapZoom written 13 times in the run (who: not known).
  Fixed 2026-12-05 (expected): FadeDetached.lua's walk split over frames (its place kept: a stack of frames
  left, the children being gone over and where), at most BUDGET_MS (1.5 ms) a frame; a frame's children read
  16 at a time into kept lists, not select(i, ...) each (every call copied them all: offline, 2 ms for 1543 of
  them). Offline (Tools/offline/detachedwalk.lua), 1543 pins: whole walk 4.1-4.7 ms -> 2.4-2.7 ms in all, over
  3 frames. The 800-part cap now checked as a child is gone into (the stack's push), as Walk did.
  ns.perfOld.detachedSplit: the whole walk, as before. Measured run qd6ff: wrong. The split walk went over 3044
  of the minimap's parts where the whole one went over 1366 (7.3 ms in all, not 3.8): a stack of all of a
  frame's children first went into many more of them before the cap. Fixed the same day: one kept list of
  children per depth, gone into in Walk's order; the offline check now pins the parts visited and found the
  same as the whole walk's, a tree over the cap too. Measured run q6853 (c2e317a9): the same parts, MinimapCluster
  1390 and Minimap 1380, 0 found; whole 3.80 / 3.41 ms -> split 3.16 / 2.61 ms in all, at most 1.5 a frame in
  play. The minimap didn't fade in that run's windows: its in-play frame not seen yet (UpdateFrames worst 3.85).
  Walking leads seen there (Ashenvale, 0-3 plates, walking 0.443 ms): Minimap sweep (NodeSweep.lua:1660) 0.050 ms
  and 106 KB/s walking (28 standing); Camera script watcher 0.059 ms, 16 KB/s; Enemies in yd fade 0.056 ms,
  15 KB/s, 30 runs a second walking.
  Fixed 2026-12-05 (expected), the three leads:
  - CameraScripts.lua StepZoom: the zoom speed's ease back to yours sent past the same 15% step (it was sent every
    frame: x48 cameraZoomSpeed in q6853's console). 120 -> 23 writes an ease back (Tools/offline/speedwrites.lua),
    ~0.7 ms each (the turn speeds' figure, not measured for the zoom): ~0.03 ms a frame over a 10 s walk.
  - NodeSweep.lua Candidates: the names a dot is matched against kept till the kinds, font, added or learned names
    change (or herb names still load): 13.6 -> 0.1 KB a dot heard offline (Tools/offline/dotnames.lua). ~70 KB/s
    walking expected (how many dots were heard walking: not known).
  - Effects.lua NearUpdate: a fade stepped at most 30 times a second between looks: 121 -> 43 steps a 2 s fade
    at 80 fps, the level within 0.017 of the old (Tools/offline/nearstep.lua): ~0.03 ms a frame, ~9 KB/s walking.
  Measured run q9bdd (ed04ce53, plus other sessions' uncommitted edits to the same fade and sweep files loaded):
  the zoom ease back 48 -> 9 cameraZoomSpeed writes; Camera script watcher 0.059 -> 0.020 ms a frame, 16 -> 13
  KB/s. Minimap sweep: not among the 20 biggest parts either window (was 0.050 ms, 106 KB/s); whether it heard
  dots there: not known. Enemies in yd fade NOT better: 0.067 ms, 16 KB/s, 48.7 runs a second walking (skipped
  frames count as runs); what a step costs now, and whether the other session's change to the same look moved
  it: not known (no split of its steps logged).
  Counters added (dddc56c6), while recording: "near fade: frame skipped", "near fade: look", "near fade: plate
  stepped". Offline, a 2 s fade at 80 fps: 121 frames run = 77 skipped + 44 steps, 9 looks, 43 plate steps.
  Next walkreal run says which of the three its runs a second are.
  Measured run q464a (dddc56c6, a city, 40 -> 11 plates, CineMode, out of a fight): Enemies in yd fade 0.0032 ->
  0.0176 ms a frame walking, 15.3 KB/s, 9.8 runs a second, all of them looks ("near fade: look" 1.7 -> 9.8, woken
  by NAME_PLATE_UNIT_ADDED); frames skipped and plate steps not among the counts that grew. About 1.6 KB a look.
  Not the same place as q9bdd (0.067 ms), so the drop is not this fix alone. Walking's biggest part now:
  Plates/PlateLayout.lua hook UpdateAnchors 0.021 -> 0.118 ms, 5.5 -> 39.1 KB/s, 33 a second (its SetPoint hook
  66 -> 465 a second): not dug into yet.
  Dug in (layoutpass bench, bf506605): all the hook's garbage was the debuffs hung on the bar: Loops rebuilt
  the bar's and the cast bars' frame's anchors from the recipe every pass (24 paths searched, new tables).
  Fixed 1a0728c2: kept per frame till the recipe, unit frame or its plate changes; one seen table, one hang
  table (ns.perfOld.layoutAnchors the old). Bench 0.74 -> 0.005 KB a pass. Expected walking: most of the
  39 KB/s, and part of 0.118 ms a frame (how much of a pass's time the check was in game: not known).

- 2026-12-05 (/perf, row 49), not built: (1) the camera director's guard awake through fights and a busy pace (RestNo's "fight", "not quiet": 0.50 calls a frame), on a 0.1 s timer step instead: ~0.010-0.013 ms a frame, risk: a fight start seen by UnitAffectingCombat alone, glide/emote 0.1 s late; (2) its "mouse on the camera" stay-awake (0.171 a frame, ~0.003); (3) the rest's other parts at 0.25 s in a fight with only the ready icons' 0.1 s due (~0.010-0.018); (4) the top-level frame walk ({ UIParent:GetChildren() } every list round, ~8.6 KB, ~1.9 KB/s) skipped on an unchanged child count, a full walk every 6th round; (5) hover answers aged when the mouse moved (spikes only, 1.1-1.4 ms); (6) CutLines' closures and line tables (~4 KB/s, unconfirmed); (7) the detached walk paused mid-root at a ms budget (spikes; per-depth tables must not bring fix 22's garbage back).

- Fight-change frames left (qd368, new code): fight start "camera and settings" 1.5 ms of our own
  (UpdateCVarsForFight's decisions + StopOrbitNow), the update tick running both halves in a fight's
  end frame (~2 ms, Core.lua OnUpdate: perf-fights' idleTick hunks are next to it, tell them first),
  CombatVision REGEN handlers 0.6-0.9 ms, the Drain ring's 1.1-1.8 ms look minus its tooltip.

- 2026-12-04 (fix 44), counted by bench perf garbage2 before any fix: (1) the range spell read every 3 s (Frames.lua FindRangeSpells, RANGE_LOOK_EVERY): C_Spell.GetSpellInfo per bar spell, a new table each; suspected as most of the plate marks When check's 2.75 KB a call in fights (up to ~4 KB/s); fix if counted: read on the rings' bar/spell events plus every 60 s. (2) Cooldown bars in fights: C_CooldownViewer.GetCooldownViewerCooldownInfo every 0.5 s an icon with a secret spell id, C_Spell.GetSpellCooldown a second a ready spell (~3-4.5 KB/s estimated); fixes: the icon's own GetCooldownInfo first, C_Secrets.ShouldSpellCooldownBeSecret before asking. (3) The top-level frame walk each list round (~8.6 KB a round): only on a child count change, a full walk every few rounds (a swapped frame could wait ~30 s). Not known: "rest of setup" 0.55 KB a pass; the last ~0.6 KB/s of "peeks and minimap reveal"; whether UnitPosition and map world places share an origin.

- 2026-12-03 (fix 36): a range-ring re-read is ~115 KB of the game's spellbook tables (bench qb0e7). How often bar/form/spell events re-read it in fights is not measured; if often, compare the bars' spell ids first and skip the spellbook read when they match.

First /perf dig, 2026-11-22 (4 agents, each claim checked in code):

1. ns.plates.FriendRowWanted (Effects.lua:3951) goes over all of ns.db
   (~8,300 keys) 6 times every 10 s out of fights: the 5.7-9 ms UpdatePlates
   spikes. Fix: cached candidate key list, rebuilt on profile load.
2. GetCombatShownFrames kept only 2 s (SHOWN_STEADY, Frames.lua:5057) while
   its inputs hold: ~0.8 ms of each 3.3 ms UpdateFrames pass. Raise while
   ns.SlowChecks.
3. Idle tick never quiet: any non-soft wake (chat lines, peeks) or a shown
   GameTooltip holds the full 0.03 s tick (Core.lua:3995, 4054): 26.6 ticks/s
   instead of ~10. ~0.085 ms a frame.
4. FindQuestieIcon (Plates/PlateParts.lua:1455): closure + {GetChildren()}
   per plate per sweep, ~14 KB/s at 40 plates.
5. Plate parts keeper keeps parts of removed plates in `held` (REMOVED
   doesn't let go): 0.045 ms a frame at 5 plates. Check the pool size first.
6. CooldownFlash OnUpdate runs every frame with nothing recharging: 0.035 ms.
7. Small garbage: NodeSweep.lua:2636 note string and `nodes = {}` every pass;
   FrameLinks.lua:112/128 `claims[part] or {}`; GetNamePlates() up to 6 times
   a pass.
8. Later, bigger: UpdateFrames fast path for plain settled entries (~0.5 ms a
   pass), needs an offline equivalence test.
- Latent: platesDirty cleared only when plates are filtered (Effects.lua:4171).
- Timers to add (cost nothing unprofiled): ns.plates.FriendWants/FriendRowWanted/
  OffscreenWhy, UpdateLockedPlates, duels.Sync/Update, PlateParts watchers.
- Fights not recorded since 2026-11-11 (~1.1 ms/frame then).
- Analyzer note (rewritten 2026-11-30, audit A9, OK'd by the user): a deep
  run's "not timed" gap holds only the part of each section's own wrapper
  outside its time; every other wrapper is inside the section times. Was:
  "mostly the profiler's own wrapper cost", which hid real untimed code
  (Tools/perf/wrappertest.py; the 11-23 18:53 deep run: 0.312 ms a frame).

2026-11-22 02:20 recording (fixes 1-4 in, but slow checks off: not comparable):
UpdatePlates worst 4.76 ms (was 9.01), WarmCombatShown 0.6 ms a call x 0.52 a
frame (slow checks off: renewed every 0.2 s), UpdateFrames 2.36 ms x 4.6/s.
New lead from the "tick busy" counts: **GameTooltip shown on 61% of frames**
held the full tick pace (Core.lua ns.Pace, Flag(GameTooltip:IsShown())), moving
23%; the wakes fix 3 covered are now under 4%.

2026-11-22 02:28 (12 s after /reload): 0.540 ms/frame real, 49.6 KB/s. Not like
for like with 01:40 (0.416, 2 min after login, no name-only plates): the slot
build ran all through (ns.SettingSlot/MarkRowDefault ~90 calls a frame, mostly
wrapper cost; ns.ApplyModules + ConvertOffGrids ~20 KB/s), and name-only plates
ran "Plate names" every frame (0.038 ms, 14 KB/s for 4 plates). The analyzer
now warns about recordings started within 180 s of a login.

Next leads (ranked):
1. (done: fix 5) GameTooltip hold.
2. GetCombatShownFrames still worked out most passes: find which compared
   input moves (count each in Kept while profiling).
3. "Plate names" (Plates/PlateParts.lua:3342): 14 KB/s for 4 plates (DrawName
   every FAR_CHECK, pcalls per plate).
4. Plate parts keeper 0.045 -> 0.103 ms a call at similar plates: held parts
   of gone plates grow over a session (old lead 5).

2026-11-22 13:33 Forever, open world, fights 44% of frames (first fight run
since 11-11): 0.558 ms/frame real, 70 KB/s, 2.0% of frames over 5 ms, worst 14.
- UpdateFrames 3.27 ms a pass x 7.2/s (worst 12.5), 24 KB/s: 10 of 12 slow
  calls are in the Calm Timer, each with GetCombatShownFrames 4-6 ms. The
  fight ticks cache (tickTables.fightTicks, Frames.lua:4979) holds only while
  `fight` (lockdown) and is cleared at PLAYER_REGEN_ENABLED, so every Calm
  Timer pass works every row out again, 8 times a second.
- UpdateFrames hidden: 6.3 ms of a 10.2 ms call untimed (its locals).
- ns.UpdateEntryClicks 534 calls/s, 6.8 KB/s (a clicksOff table per fade-out,
  plus ClicksOff's walk).
- ns.IsMinimapRevealed 7.4 KB/s (old lead 7: note string + nodes = {}).
- ns.QuestFocusTick 1.5 ms in several slow calls.
Analyzer: kinds now by fight share from the counts (not the start state).

2026-11-22 14:02 Forever, open world, normal UI (CineMode off: "stays off while
moving"), fights 22% of frames: 0.246 ms/frame real, 16 KB/s, 4 of 9,559 frames
over 5 ms, worst 7.3. Fight cost with CineMode off is low. Fix 6 not measured
(the list is only asked in CineMode).
- ns.RefreshUnitStyle (Style/UnitStyle.lua:2706): 1.25 ms a call, 0.4/s, worst
  2.2; 2 closures and 8 string builds a call.
- Camera rows chain (ns.CameraRowsScripted -> SceneLead -> TriggerRowNow ->
  TriggerSetting, Camera/CameraRows.lua): ~3 KB/s, CameraRowsScripted makes a
  table each call.
Analyzer: fight share now over the frames the slow checks were asked on (they
aren't asked every frame out of CineMode; 13:33 reads 78%, not 44%), and a
Dev/ test's wrapper is no longer given as a function's source.

2026-11-22 14:11 Forever, open world, CineMode, fights 79% (12 s after /reload):
0.518 ms/frame real (13:33: 0.558), 68 KB/s, 1.1% over 5 ms (was 2.0%), worst
28.8. Slow calls: 10, still UpdateFrames 8-17 ms with GetCombatShownFrames
4-10 ms in most.
- GetCombatShownFrames' spikes are not its rows' ticks (fix 6). Left in it:
  ns.RuleShows per row (6.4 calls a frame, ~0.5 ms a list) and untimed locals
  (PlaceListsHere, KeptHere/IsListOn in the extra frames loop, the spellbook
  loop). Next: time those parts (reassign the locals through ns.Profiled, no
  new locals) and record again; no more guessing at it.
- ns.UpdateEntryClicks 1.2-2.1 ms in single calls (slow call lines): the
  ClicksOff walk over a frame's children as it fades out.

Timers added 2026-11-22 (cost while not recording: one ns.profiling check a
part): ns.ProfileAdd(name, ms, kb) in Profiler.lua records a code-timed part
under the running section (and names it in slow call lines from 0.5 ms).
- GetCombatShownFrames: "combat list: ..." fight target and cast, place
  lists, fight ticks and rule facts, rows' rules, rows' ticks, rows' fight
  hold, rows other, spellbook bars, added frames; and change check (Kept).
  Test: combatshownhold.lua (listed, add up to no more than the list, none
  timed while not recording).
- ns.UpdateFrames: its /cine debug framepass parts go to the profiler while
  recording ("frames pass: switches, combat list, rest of setup, mouse hover,
  peeks and minimap reveal, cooldown bars, groups, unit frame parts, death and
  minimap, targets, applying, after"). Not testable offline (the pass doesn't
  return on the stand-in): the next recording shows them.
Next recording: a CineMode fight run, 3 min after /reload.

2026-11-22 14:41 Forever, open world, CineMode, calm (0% fights; 27 s after
/reload): 0.305 ms/frame real, 40 KB/s, 0.2% over 5 ms (30 of 12,982), worst
15. The new timers work (slow calls name the parts).
- A full combat list (calm, not kept): ~3.4 ms = rows' ticks 1.8 + rows'
  rules 1.5; every other part under 0.15 ms. So out of fights the list is its
  ~300 rows, half ticks, half rules.
- Frames pass parts, a pass: targets 0.84 ms, mouse hover 0.58, rest of setup
  0.23, combat list 0.26 (mostly kept), applying 1.09 (one 12.6 ms, the
  recording's first pass).
- One-offs in the first 20 s: UpdatePlates 13.2 ms, UpdateFadingFrames 10.4 ms
  (likely login work; check in a run started 3 min after /reload).
Still wanted: a CineMode fight run with the timers, for the list's 4-10 ms in
fights.

2026-11-22 14:50 Forever, open world, CineMode, fights 81% (12 s after /reload):
0.335 ms/frame real (14:11: 0.518; 135 fps here vs 89), 70 KB/s, 0.5% over
5 ms (was 1.1%), worst 23. Slow calls (8-14 ms) = combat list 4.4-5.9 +
applying 3-6, at fight ends.
- A full list: rows' rules 1.4 ms every rebuild, rows' ticks 3.5 ms at the
  one rebuild a fight's end (0.28 on average: fix 6 holds). The rest < 0.5.
- But in a deep run each row calls 3 wrapped ns functions (RuleShows,
  RuleTest, FollowKey, ~1.5 us each): 300 rows x ~4.5 us = ~1.35 ms, nearly
  all of "rows' rules". The list's spikes are mostly the profiler's own cost.
- "applying" 5-6 ms at a fight's end: ~170 frames starting to fade at once.
- Frames pass "targets" 1.2 ms a pass on average (the steadiest part).
Next: a NORMAL fight run (`/cine profiler 120`, no deep) for the real spikes
(the game's Over5Ms) before any more list work. Analyzer and /perf skill now
say so for deep runs.

2026-11-22 15:01 Forever, NORMAL run (no wrappers), open world, CineMode,
fights 30%, 82 s after /reload: **0.421 ms/frame (the game's figure), 35 KB/s,
29 of 13,971 frames over 5 ms (0.2%), none over 10, worst 8.1 ms**; one slow
call (8.1: applying 3.7, targets 1.6, combat list 0.9).
- Combat list real: 0.12 ms a call, worst 1.9 (deep read 4-6). Done with it.
- Frames pass: 2.5 ms a pass x ~6/s. "targets" 1.26 ms a pass = half of it,
  the biggest real part (~170 entries, ~7 us each): old lead 8, the fast
  path for plain settled entries. "applying" 0.61 (worst 4.3 at fight ends).
- Fixed: the timers gave the whole pass's / list's garbage to "frames pass:
  after" / "combat list: added frames" (now time only; the parent rows carry
  it). Analyzer: deep and normal runs are now different kinds.

"targets" dug 2026-11-22: it isn't the ~170 plain entries. In the 14:50 fight
run ns.QuestFocusTick (Frames.lua, Quest tracker's Show just that quest) took
0.72 of targets' 1.22 ms a pass (60%); calm, 0.005. On about half the passes
it gets past its early return and ApplyFocus walks every section, block and
bar of the game's tracker. A skip-when-settled fix needs to know whether the
game puts block alphas back itself (no engine rule says): so a probe first.
- Probe (profiling only): counts "quest focus walks: <why>" (a quest shown
  alone / a tracker timer / close the gaps / others held up / fading back)
  and "settled"/"fading"; times "quest focus: game's tracker" and "addons'
  trackers"; ns.FadeRelative counts, for the walk's parts (ns.fadeRelativeTag),
  "the game changed it" / "set" / "already so". Test: questwalkprobe.lua.
- Next: a NORMAL fight run with quests tracked. If the walks are settled and
  "already so" with "the game changed it" near 0, walk only while fading or
  on a tracker change; else walk on the game's redraws only.
- Note: Frames.lua's main chunk is at Lua's 200 locals (a new local
  function broke the load; luacheck doesn't see it). Compile check:
  python -I -c "import lupa.lua51 as l; ..." loadfile.

2026-11-22 15:11 Forever, NORMAL, open world, CineMode, fights 69%, 64 s after
/reload: **0.302 ms/frame, 39 KB/s, 11 of 18,669 frames over 5 ms (0.1%), none
over 10, worst 7.05**: the best fight run yet. No quest walk at all (no probe
counts): frames pass 1.64 ms a pass, targets 0.47 (15:01: 2.52 and 1.26), so
the walk is ~0.8 ms of a pass when it runs. The probe still needs a fight on
a tracked quest's mobs (the walk runs while Show just that quest focuses one).

Benchmarks, 2026-11-22: `/cine debug perf` (Dev/PerfTest.lua) times the hot
code in a state the test sets up (CineMode on, a quest revealed alone by
ns.PerfQuestReveal), one call a frame x 60, exact KB a call, with ProfileAdd
parts: frames pass, combat list afresh / kept, plates pass, friendly plate
rows, quest walk settled; and a 10 s live hold of the quest walk with the
probe's counts (the answer the walk fix waits on). Results in
CinematicDB.perfResults / perfHistory; `analyze.py --bench` compares each
with its last run. Offline: Tools/offline/perftest.lua.

2026-11-22 15:26 first /cine debug perf (Forever, Teldrassil, CineMode, 170
frames, 0 plates, 38 fps): 9 pass, 15 s, nothing to do. Per call:
| Step | ms | p95 | worst | KB |
|---|---|---|---|---|
| frames pass | 1.552 | 2.06 | 2.38 | 0.71 |
| combat list afresh | 0.793 | 0.90 | 1.05 | 0.30 |
| combat list kept | 0.069 | 0.11 | 0.19 | 0.00 |
| plates pass | 0.049 | 0.07 | 0.11 | 0.01 |
| friendly plate rows | 0.114 | 0.07 | 3.81 (one relist) | 0.40 |
| quest walk settled | 0.822 | 0.98 | 1.14 | 0.24 |
Frames pass parts: targets 0.55, applying 0.50, setup 0.13, hover 0.08,
combat list 0.07. List afresh: rows' ticks 0.37, rules 0.15, other 0.11.
**Quest walk answer:** held 10 s, 23 settled walks touched 413 parts: the
game changed 0, we set 0, all "already so". Settled walks change nothing.
Caveat: no quest progress in those 10 s, and progress redraws the tracker
(blocks reused): walk while fading, and for a moment after a tracker change
(QUEST_LOG_UPDATE, a reveal), plus a slow safety walk; skip the rest.
Expected: ~0.8 ms off each frames pass while a quest is shown alone.

2026-11-22 15:31 second /cine debug perf (Forever, 109 fps): every step 9-17%
slower than 15:26 at 38 fps (one run each: noise between runs is that big;
compare steps within a run, or several runs). Quest walk 0.933 ms, walked
47/47: the fix above was held off by Close the gaps.

2026-11-23 17:10 Forever, DEEP, open world, CineMode, fights + Calm Timer 100%
(back-to-back pulls, the Calm Timer never ended), 70 fps: 1.105 ms/frame real,
294 KB/s, 7.3% over 5 ms. /perf dig (5 agents, each checked in code):
- 145 KB/s was the Cooldown Manager drain ring's tooltip build (Lightning
  Shield, 4/s): fixed before the next run by TIP_RETRY (UI/CooldownRing.lua).
- Fixes 8-10 above. Left as leads, ranked:
  1. UnitName* name sets taken up at each fight's end and let go at the next
     pull (Effects.lua NamesOnPlates' KindShown ignores the Calm Timer): 10
     SetCVar a fight, ~8 ms. Behavior change (names through the Calm Timer):
     the user's call. Also ApplyCVarSet writes unchanged values.
  2. FadeDetached Walk: one root's whole tree in one frame (5.4 ms worst at
     fight ends) + {GetRegions()}/{GetChildren()} per node: resumable walk.
  3. QuestStandIn REBUILD 0.2 < the 0.24 s between calls: rebuilds every call
     (~7 KB/s); minimap quest look ~20 KB/s; CenterCooldownIcons' PlaceBar
     closures ~8 KB/s.
  4. Quest walk on every quest event in fights; frames pass at 4/s through
     the Calm Timer; Visual Effects rows asked every tick in CineMode (Core.lua
     effectAsk bypass): ~0.025-0.04 ms a frame each.
  5. Vitals: ~45 double-metatable look reads a frame (~0.03-0.05 ms).
- Ruled out: WarmCombatShown's 4.5-8 ms deep spikes (~0.005 ms/frame real).
- Analyzer bug: the "Vitals" section's source is found by the bare function
  name ("Update"), first match wins (Effects.lua duels.Update); it's
  Atmosphere/LowHealth.lua's Update.

2026-11-23 18:34 Forever, DEEP, open world, CineMode, calm, 15 plates, 79 fps:
0.959 ms/frame real (game 1.210, wrappers 0.251), 63 KB/s, 0.6% over 5 ms.
The AddOn list's 8% = ~1 ms at 80 fps (12.5 ms frames). /perf dig (5 agents,
each checked in code): fixes 11-14. Left as leads:
1. UpdateFrames' 1 s timer pass in settled CineMode (Core.lua CINE_SLOW_PASS):
   all ~170 entries run the whole target chain, all ending where they were;
   ~1.5 ms real a pass. Fast path for plain settled entries (old lead 8) or a
   cursor spreading it over frames; needs an old-vs-new equivalence test.
2. SetHeldSpeed: mute StatusTrackingBarManager's CVAR_UPDATE while a speed
   is held (untested for taint), or call C_CVar.SetCVar (one hook pass, not
   two); measure the split first: /cine debug cvarcost with XP bar looks on/off.
3. Memory: the AddOn list's 91 MB is about half uncollected garbage (41-61 MB
   live measured collected before). Release Cinematic.lua SavedVariables is
   6 MB, ufDriftLog alone 4.5 MB: drop it in a migration. Dev/*.lua tests
   ~4-5 MB compiled in the dev copy only. /cine debug pagecost = the collected figure.

2026-11-23 18:53 Forever, DEEP, city, CineMode, calm, 5 plates, 40 fps, 32 s
after /reload (fixes 11-14 loaded): 1.263 ms/frame real, 59 KB/s. Fix 11
confirmed: Plate parts keeper 0.034 ms a frame at 5 plates (0.10 on 11-22 at
5), no "put back by the sweep" count. Like-for-like normal runs: 11-22 15:01
0.42 ms (game) -> 11-23 17:57 1.23 ms; time no timer covers 0.13 -> 0.56 ms:
11-23's new per-frame code is untimed (weather screen effects, the Mouseover
row's hoverWatch, CooldownRing/CooldownStacks watchers, CooldownMissing
ticker, FadeDetached walker). Next: time them, then one normal run.

2026-11-30 13:11 Forever, normal, open world, CineMode, fights 71% of frames, 78 fps (the audit's
in-game check; vs 11-23 19:47, 113 fps, fights 100%): game 1.108 ms a frame (0.929 then), but
86 ms a second against 105: the frame figure is up by the lower fps (Update tick 32.7 ms a
second now, 32.9 then). Not timed: 0.137 ms a frame (0.390 then): the audit's timers name most
of it (Shoulder Cam follower 0.183 the biggest, after its garbage fix). Garbage 153 KB/s (73.5
then): newly timed code's, not more made (Personal mana cost events 19.3, Drain ring watcher
17.5, Enemies in yd fade 11.4). Slow calls: one (8.2 ms); its own times read right (the combat
list holds GetCombatShownFrames). Leads: Detached parts walk 2.2 ms a call, 36 KB a call
(inline in SetEntryAlpha); SetEntryAlpha 0.024 ms a call (0.012 then: not known why; moving 23%
of frames, 1% then); Drain ring watcher 0.51 ms and 4.1 KB a look; Personal mana cost events
2.95 KB a call.

2026-11-30 13:59 Forever, normal, open world, CineMode, fights 100%, 80 fps, 115 s after
/reload (fixes 20-24 loaded): 0.979 ms a frame (13:13: 1.108), 132 KB/s (153). Fixes measured:
Personal mana cost events 19.3 -> 2.3 KB/s; Drain ring watcher 17.5 -> 7.8 KB/s (4.13 -> 1.73 KB
a look); Enemies in yd fade 11.4 -> 4.8 KB/s; Detached parts walk 35.8 -> 0.19 KB a walk. Not
timed 0.102 ms a frame. "Settings page made ahead" 0 at 115 s: the page builds were done.
Since then /cine profiler makes any pages still waiting before it records (ProfilerPage.lua).

2026-11-30 14:19 Forever, normal, fights 77%, 77 fps (8 s after /reload; the profiler made
11 pages first): frames pass 7.8 a second, 1.84 ms a pass. Why it ran (a second): a frame still
fading 5.2, its timer 1.3, modifier key 0.6, wakes 0.6. Held by (entries a second): totems 10.0,
bars 6.2, cooldowns 3.6, target 3.1, player 2.8, prd 1.8. A fading frame forces a full pass
every 1/8 s in a fight (Core pass.fightWait), every frame when one can't fade alone (unit
frames, prd, the art stand-in, the quest tracker). Lead: a totem frame that never settles
would hold full passes all fight; counts by frame and "stuck" added for the next run.

2026-11-30 14:29 / 14:38 (normal; fights 9% / 85%): nothing stuck ("frames pass held, stuck"
none). 14:29: the totem and stance bars and the PRD faded in and out together ~2.3 times a
second each; 14:38: totem, swing and action bars came up ~10 times each, all by the
fight/target column; the fading passes held most by the quest tracker (136 entry-passes),
TargetFrameToT and FocusFrame (97), BuffFrame (97), PetFrame (88). So the fades are play
(fight starts and ends, targets); their cost is that a fade of a frame that can't fade alone
(quest tracker, unit frames and their parts, PRD, the art stand-in) makes every fading pass a
full one over ~170 frames. Lead: let those fade in the cheap pass, one kind at a time.
(Count lines now give their totals: a rare count read 0.000 a frame.)

2026-12-03 06:24 Forever, normal, open world, CineMode, fights + Calm Timer 88%, 89 fps, 91 s
after /reload: 1.227 ms a frame (11-30 14:19: 1.105), 225 KB/s (130), game's frames over 5 ms 109
(59). Timed code cheaper (0.958 -> 0.837); the rise all untimed (0.147 -> 0.390): fix 27 names it.
Per-part KB in the frames pass only recorded since 411a9c5 (12-02): "new" part garbage was there
before. Dev copy: ~17 KB/s of Personal mana cost is its always-on trace (LogDetailOn), not players'.
UpdateReadyOnly: calls a frame unchanged (0.35 -> 0.32), cost a call 0.125 -> 0.375 ms, 0.23 -> 1.6
KB. Leads (not done, the user's call): hold fight ready passes to 10 a second (every
SPELL_UPDATE_COOLDOWN / player UNIT_AURA sets readyPace.due: up to ~0.076 ms a frame, ~29 KB/s; a
proc up to 0.1 s later); the mana-after lists built each casting tick with Mana text off (up to
~11 KB/s); QuestGlow low.Shown (~8 KB a look, not confirmed); reuse fightTicks' tables (1-3 KB/s);
one icon walk a pass, not two (~0.21 ms a pass; the two walks may see different icons).

2026-12-03 update tick pace (Core.lua ns.Pace, idleTick.SettleDone; bench perf walkpace, run q03b3,
Forever, Stormwind, CineMode, 39 fps): walking no longer holds the full pace (CINE wait, in CineMode
or out; pace.moving keeps the camera director's walking step): 20.0 -> 10.0 ticks a second, 0.758 ->
0.551 ms a frame. A hard wake's hold (target, zone, cast, mount...) lets go SETTLE_GRACE (0.2 s)
after it once nothing fades (frames settled, RestMoving nil), not fade time + 0.5 s: a target
change a second 20.7 -> 11.8 ticks a second, 0.624 -> 0.583 ms a frame (q qebc5: 0.624 -> 0.509).
Checked cheap with nothing changing, left as they were: UpdateCVars 0.048 ms 0.01 KB a call,
UpdateTaxi 0.015 ms, UpdateReadyOnly between passes 0.052 ms (its event pace: adb045a2). Test
lesson: a stood-in walk (ns.playerMoving = true) is cleared within a frame by ns.IsAutoRunning's
IsPlayerMoving read; benches stub it (walkpace, tickpace). Run qebc5 measured standing still twice.

2026-12-03 update tick in a fight (Core.lua ns.Pace, idleTick.RestWhy; bench perf fightpace, run
q515c, Forever, Wetlands, CineMode, 95 fps, a mob fight): a fight no longer holds the full pace on its
own (53% of frames "tick busy: fight" in the 12-03 10:24 open world run). Its start still runs that
frame (fightStarted, busy) and holds the full pace for its fade in; a frame fading in it keeps the
full pace; quiet, it waits CINE in CineMode or out. The second half runs its 0.1 s in a fight too
(each of its parts moving still every tick). pace.fight keeps the camera director's 1/30 s step and
the plate keeper's every-frame sweep. Old 31.3 -> new 13.0 ticks a second, 2.2 -> 1.8 frames passes
a second, 0.510 -> 0.449 ms a frame (one pair held in the fight; the second ran after the mob died,
left out). The fight's fade in (new): 0.05 s from PLAYER_REGEN_DISABLED to settled (combat fade in
0.20 s). Replay of calibrate-quest-forever, old (ns.perfOld.fight) vs new: update tick reads 2890 ->
2504 a second; its ms estimate swung -0.07 / +0.02 between runs (noise). Not done: keeping the fight
from PLAYER_REGEN_* instead of InCombatLockdown + UnitAffectingCombat each frame (why both are asked
not known).

2026-12-03 16:35 frames pass safety timer, what it catches (bench perf passtimer, run q0083, Forever,
Stormwind, CineMode, slow checks on, solo, 170 frames, 40 fps; probe: Frames.lua tickTables.TimerProbe,
profiling only). Standing still 30 s: 0.97 timer passes a second, the only whole passes; walking (stood
in) 15 s: 0.87 a second. Of them: changed a frame's target 0, a rule word moved 0, did nothing 0, ALL
only put back a faded frame's alpha (ReapplyIfChanged): raidready twice a pass, and
CompactPartyFrameMember1/5 Name, AggroHighlight, SelectionHighlight once each, every pass, solo. Why
those 7 read a different alpha each pass is not known yet (the game, or our own code setting them). The
inventory of what has no wake (rule words, holds and peeks, group checks): in the session's report; the
fix (events, deadline wakes, narrow polls, a longer timer) waits for the user's OK.

2026-12-03 18:20 frames pass safety timer replaced (bench perf passtimer, Forever, Wetlands, level 31
druid, solo, CineMode, slow checks on; old = ns.perfOld.passTimer, old and new windows taken in turn
twice). Built: each held state gives its end time (ns.WakeFramesAt, Core.lua: Calm Timer, peeks,
holds, reveals, cooldowns, minimap sweeps, chat scroll, resource bar rest), more events (tracking,
quest watch, world timers, death, control), and ns.FramesWatch every 0.25 s compares only the facts
the rules use (factsUsed, camera, taxi, group checks) and puts back a faded frame the game reset
(framesResetWatch) without a pass. The safety timer is 5 s in CineMode (old 0.25-1 s), 2 s out of
it (old 0.5). Rounds: q5cbd standing still 1.10 -> 0.40 whole passes a second, walking 1.00 -> 0.38;
q665d standing still only 0.94 -> 0.75: the minimap quest look renewed its hold at every pass and
each pass booked a wake at the hold's end, 3 s on, 0.30 a second; q5703 still 0.30 a second from
another reveal's hold (not known which; fixed for all: NodeSweep.lua cursor.HoldEnd books it only
when no reveal held it that pass); qc3e4 standing still 1.00 -> 0.25 (windows 0.38, 0.12), walking
1.17 -> 0.50, the 5 s timer itself 0.00 a second; every faded frame still faded. Our ms a frame
about the same (standing 0.340 vs 0.382, walking 1.152 vs 1.125, noisy windows); FramesWatch 0.0032
ms a frame. Offline: Tools/offline/passwake.lua (each watched fact wakes the pass), questlookidle.lua
(no hold-end wake while held). The 7 reset alphas' cause is still not known (no outside SetAlpha
caller seen in 10 s).

2026-12-03 frames pass measured bare (bench perf frames, run q8e44, Forever, Stormwind, CineMode, 170
managed, 40 plates, 29 fps, settled): the profiler's own part timers (~7 clock reads a frame, the
ReapplyIfChanged wrap) cost 0.97 ms of a timed 2.50 ms pass: bare 1.535 ms, 0.34 KB a call. With the
mouse's answers let go before each pass, as a pass a second apart has them (kept 0.6 s; calm passes
come ~1 s apart): bare 2.134 ms, 0.36 KB (timed 2.725: hover 0.66, applying 0.84 of which kept faded
0.43, targets 0.68, rest of setup 0.11, peeks 0.11, combat list 0.09, after 0.09; targets 0.01 KB).
So in play a calm pass is ~2.1 ms real, not 2.9; ~0.6 ms of it the hover asked afresh; its garbage
~0.35 KB, not 10 (the recordings' KB is mostly the profiler's own count strings and fading passes).
Plan (/perf dig, 4 agents, waits for the user's OK): hover answers kept across calm passes; a dirty
set (target chain only for rows whose inputs changed, ~40 frames always walked); part timers made
cheap; chat background fading in the cheap step.

2026-12-03 every update loop outside the update tick (bench perf otherloops, run qa69e, Forever,
Wetlands, level 31 druid, solo, CineMode on; each loop timed by the file:line that set it,
Diagnostics.lua ns.loopAudit, with its KB; the camera director's guard wrapped by the step). 10 s
each: standing still 92 fps, walking (stood in) 86 fps, a fight 102 fps.

| | standing still | walking | fight |
|---|---|---|---|
| us (the game's profiler), ms a frame | 0.341 | 0.448 | 0.507 |
| the update tick | 0.084 | 0.112 | 0.136 |
| every other loop, in all | 0.165 (19 KB/s) | 0.227 (18 KB/s) | 0.271 (347 KB/s) |
| left: events, timers, hooks | 0.092 | 0.109 | 0.100 |

ms a frame, KB a second, share of frames it ran (EF = every frame); "-" = not running:

| loop (file:line, name) | standing still | walking | fight |
|---|---|---|---|
| Director.lua guard + its steps (raw script) | 0.0425, 0.3, EF | 0.0674, 0.0, EF | 0.0343, 0.6, EF |
| NodeSweep.lua:1650 Minimap sweep job | 0.0151, 10.1, 18% | 0.0167, 8.0, 15% | **0.0511, 330.9, 19%, worst 17.7 ms** |
| SelfTextStyle.lua:437 your own numbers board | - | - | 0.0313, 0.0, 52% |
| ShoulderCam.lua:4235 Shoulder Cam driver | 0.0222, 0.6, EF | 0.0268, 0.5, EF | 0.0154, 1.6, EF |
| CooldownMissing.lua:518 Cooldown Missing pass (0.25 s timer) | 0.0159, 0.0, 4/s (~0.4 ms a look) | 0.0203 | 0.0141, 0.5 |
| CombatTextStyle.lua:2117 combat text numbers | - | - | 0.0194, 0.0, EF |
| Effects.lua:895 Plate keeper | - | - | 0.0187, 0.0, EF |
| CameraScripts.lua:3399 Camera script watcher | 0.0062, 0.8, 9% | 0.0167, 1.8, 20% | 0.0104, 1.9, 17% |
| PlateParts.lua:2922 Target colors | - | - | 0.0153, 0.3, EF |
| CooldownRing.lua:707 Drain ring watch (0.25 s gate) | 0.0111, 0.3, EF | 0.0147, 0.3, EF | 0.0098, 0.3, EF |
| CursorHide.lua:518 Cursor hide | 0.0118, 0.0, EF | 0.0136, 0.0, EF | 0.0094, 0.0, EF |
| Frames.lua:11650 Cooldown numbers (0.5 s timer) | 0.0072, 0.0, 2/s | 0.0094 | 0.0063 |
| PlateParts.lua:3964 Plate marks When check (0.5 s timer) | 0.0070, 3.8, 2/s | 0.0091, 4.0 | 0.0066, 7.4 |
| ShoulderCam.lua:2899 Shoulder Cam self select | 0.0040, 1.0, 4% | 0.0059, 1.1 | 0.0004, 0.0 |
| Core.lua:4023 Camera speed watch | 0.0047, 0.0, EF | 0.0057, 0.0, EF | 0.0042, 0.0, EF |
| CooldownStacks.lua:217 Cooldown stacks (0.2 s gate) | 0.0045, 1.8, EF | 0.0052, 1.8, EF | 0.0039, 1.8, EF |
| PlateParts.lua:228 Plate parts keeper | - | - | 0.0042, 0.2, EF |
| ChatCopy.lua:465 Chat copy button | 0.0038, 0.0, 10% | 0.0051 | 0.0032 |
| Chat.lua:1317 Server message watch | 0.0038, 0.2, 4% | 0.0045 | 0.0037, 0.8 |
| Effects.lua:3491 Enemies in yd fade | 0.0014, 0.3, 5% | 0.0018 | 0.0037, 0.5 |
| StylePages.lua:1741 a style preview's hover watch | 0.0021, 0.0, EF | 0.0024, EF | 0.0017, EF |
| QuestGlow.lua:1319 quest giver look steps | 0.0010, 0.0, 6% | 0.0012 | 0.0012 |
| the rest (RangeLooks, RangeHint, SelfText/CombatText gates, Vitals LowHealth.lua:2240, QuestGlow:1384) | under 0.001 each | | |

Not running in this run (solo, no ring of plates, settings as they were): Heal Vision, orbit, Range
Vision draws (1 run a second), Vitals (0.4 runs a second: not secret here), Frames follow you,
Campfire, every hook on the game's frames (none ran). Not timed by the step: plain C_Timer tickers
(Heal Vision plates 0.5 s, Find found frames, Time of day 1 s, the feature loop sync 1 s, the
minimap button's glow...) and events: in the "left" row. Not known: how much of the director's
row is its guard and how much its steps (Decide); why the minimap sweep makes 30 times the garbage
in a fight (more dots heard? a sweep cut and started again?). Plan, ranked by ms saved, waits for
the user's OK: no minimap Reveal sweep in a fight (0.05 ms, 330 KB/s, the 17.7 ms frames); the
director's guard and steps split, then its walking step slower where no walk/run camera is wanted;
the Shoulder Cam driver's resting frame reading the offset CVar only every POLL; Cooldown Missing,
Drain ring and Cooldown stacks on events with a slow safety timer (their 0.25 / 0.2 s looks are
0.25-0.4 ms each); Target colors on its hooks and a 0.5 s repaint, not every frame.

Built (user OK "Build all five", 2026-12-03), measured run q9a59 (Forever, same place, each state 8 s
with the fixes turned back by ns.perfOld, then 8 s as they are), ms a frame old -> new:
Cooldown Missing (a pass on aura change or once a second) 0.021 -> 0.004 still, 0.013 -> 0.003 fight;
Drain ring (a look a second) 0.017 -> 0.004; Cooldown stacks (0.2 s only while counting)
0.005 -> 0.003, 1.8 -> 0.4 KB/s; Shoulder Cam (resting look 0.5 s, woken by the director's camera
change) 0.032 -> 0.020 still, 0.023 -> 0.012 fight; Target colors (a pass 0.1 s apart and after a
tint) PlateParts.lua 0.023 -> 0.012 fight. Every other loop in all: still 0.194 -> 0.169 (us 0.408 ->
0.353), walking 0.230 -> 0.218 (us 0.453 -> 0.458, flat), fight 0.291 -> 0.261 (us 0.538 -> 0.498).
Not shown: the minimap sweep in a fight (no sweep ran in either fight window, 0.000 both) and the
director's walking step (a Walk or Run camera is picked on this profile: as before, by design).
Found: the director's guard ALONE is 0.035-0.044 ms a frame standing still, its steps only 0.011
(4-7 a second): the every-frame look before a step (ns.Pace, OrbitAsleep, PlayingCameraScript,
NoteHeldCameraInput) is the cost, the next lead.

Guard split (bench perf guardsplit, runs q7db3 and q225d, Forever, standing still in CineMode): the
guard 0.052-0.057 ms a frame, of it ns.Pace's fresh work 0.016-0.018: the guard runs first in the
frame and pays it every frame (100% of frames; the update tick then gets it kept), so that part
only moves if the guard stops asking. A call (bench, one a frame, with ~0.003-0.006 ms of its own
overhead, a kept ns.Pace 0.003, PlayingCameraScript 0.005-0.007): NoteHeldCameraInput 0.019-0.023,
OrbitAsleep 0.017. Fix: the GamePadEnable CVar read once a second (Camera.lua PadState), OrbitAsleep
by the frame type's own GetScript, not Modules.lua's timed wrapper. Measured q225d: NoteHeld 0.023
-> 0.018 a call, OrbitAsleep 0.017 -> 0.014; the guard 0.057 -> 0.046 ms a frame (less ns.Pace
0.039 -> 0.031). Its verdict (under 70% of old) FAILED: 78%. Not known: where the rest of the
guard's ~0.03 ms a frame goes (a raw GetScript should be well under a microsecond: the bench's
own overhead, or the guard's wrappers (ns.Profiled, Modules.lua's timed SetScript)?). Next probe:
an empty function benched beside them, and the guard with its body emptied, to weigh the wrappers.

2026-12-03 fix 36 (the user OK'd 2 and 3 of the frames pass plan above). (a) The frames pass's dirty
set (Frames.lua tickTables.DirtyWalk): a frame's target worked out only where a row it goes by
(hovered, triggered, auraOnly, pinged) moved since the last pass; every frame on a move of 28 inputs
not kept by row, the combat list's answers, the odd states (death, immersive, Edit Mode, layout,
preview, frame key, Inspect, debug lines) and every 2 s; always walked: own frames, swing, chat,
buffs, tracker, minimap, unit parts, anything fading; one left standing faded still put back and its
clicks seen to. Old code ns.perfOld.frames. Test framesdirty.lua (new): two recorded minutes + 30 s
seeded mouse, alpha behind our back, fights, targets; the same alphas old and new after every pass
and step (1029/1029, 526/526), ~88 of 168 frames left standing on 161 of 218 passes; a broken hover
diff fails it (421/1027 the same). (b) Part timers: one clock read a part, not ~7 a frame;
ReapplyIfChanged unwrapped. Bench run qc59c (Forever, Wetlands, CineMode, 170 managed, 94 fps, same
run): a pass 1.635 -> 1.460 ms bare (worst 2.79 -> 2.24), 0.14 -> 0.10 KB; hover asked afresh 2.174
-> 1.969 ms; 59 of 60 passes not whole, 92 of 170 frames left standing. Timers' own 0.97 (q8e44,
Stormwind) -> 0.23 ms a pass. Saved ~0.18-0.2 ms a pass (11%), under the ~0.4-0.6 expected: a frame
left standing saved ~1.9 us; ~78 frames still walked and the setup (~0.6 ms; hover asked afresh
~0.8) stay. Leads: narrow the always-walked list (chat, minimap groups whole); hover answers kept
across calm passes (the hover probe session's area); a quest areas look landed in a bench pass at 37 KB.

2026-12-07 event audit (the user: "unless something 100% has to be on a tick, it doesn't stay
there"). The update tick's second half runs on changes, not its 0.1 s (walking, fights) / 1 s
(standing) clock: ns.RestDirty (WAKE events, settings bumps, a rule word the facts watch saw
change, the Calm Timer cut), ns.RestAt (a part's own known time: Calm Timer end, letterbox bars,
tint clock/weather/zone gap/preview, music camera handover and fatigue, ready icons' next cooldown
end, plates' filtered refresh and duel scan at the settled timer's pace, tooltip still check),
a part moving, or our settings window open (1 s). The facts watch (FramesWatch) runs while the
frames rest but only for words that can change now (FactsLookDue: evented words after their event,
position words while moving, target/focus words with that unit). Effect rows asked on a change or
when ns.factsGen / ns.settingsStamp moved; plates' skip on those stamps. Old code
ns.perfOld.restEvent. Bench (Forever, saved settings, 60 s, profiled, tick bench ms a frame):
city walk 0.1455 -> 0.0926, street walk 0.2348 -> 0.1642, walk + turn 0.3281 -> 0.2433, standing
0.0493 -> 0.0429. compare.py (our Lua at the game's speed): walking -0.07 to -0.12 ms a frame
(noisy: one run +0.03), standing -0.005; game reads 1285 -> 886/s street walk. Found on the way:
each timed run kept the 0.6 s follow going (2.7x the runs standing), and the duel scan's own due
time doubled whole plate passes (retail minute): both fixed before landing. Tests: idletick
(RestAt, RestDirty, old clock), effectask, passwake (position words while moving), tickrestmatrix
(3 speed-watch fails are HEAD's too), platefadestepmatrix; kit pace restevent. Full table:
side-session-notes event-audit.md.

2026-12-17 /perf (forever, normal run 13:01, calm CineMode, 0.354 ms a frame, 9 of 2370 frames over
5 ms; the hitches are target changes). Two fixes, not yet measured in game:
1. Cooldown bar Layout hooks (Frames.lua LaidOut): a target change lays the 3 bars out one after
another and each hook ran the pass over all 3 bars (9 bar walks, 0.4-1.3 ms a hook). Each hook now
takes and places its own bar (ns.CenterCooldownIcons(name), EachCooldownIcon's onlyBar, shownIn.barOf).
Expected: 9 -> 3 bar walks a target change, ~1-2.5 ms off the worst frames. Offline cdmlayouthook.lua:
the same places as three full passes, 15 pool walks vs 45, a left icon put back by its own bar's hook,
another bar's hook leaves a bar alone.
2. ApplyUnitFrameParts: a part the frame has no paths for is skipped before its key, Style override,
rule and facts are asked (Art always). Expected: ~0.5-0.7 ms a target change (a guess: 45 of ~100 keys;
offline stand-in 104 -> 63 keys asked with one frame). Declared difference: an unticked row of a part
the frame lacks no longer sets FRAMES.dynamic (the 0.25 s facts watcher). Offline unitpartsskip.lua
(old way: ns.perfOld.partsAll). Measure: /cine profiler 120 and change target a few times.
Leads left (not built): UpdateFrames' full walk every 2 s (DIRTY_FULL_EVERY, 0.7 ms on 6 of 9 passes),
detached parts' SetAlpha every fade step (threshold 0.02), garbage of UpdateReadyOnly and
BuildManagedListStep (source unconfirmed: bench `/cine debug perf` first).

2026-12-18 /perf (forever, normal run 15:36, CineMode, 0.581 ms a frame real, 39.6 KB/s). Two fixes:
1. Tint redraw busy flag (a3bcd62d, card 2026-12-18-tint-redraw-busy.md): a drift, clock or settings redraw
set pace.busy, so the tick's second half ran once more for nothing ("tick rest ran: tint" 1.5 runs a
second, ~0.5 ms a run). Expected ~0.005-0.010 ms a frame. Offline tintbusymatrix: redraws 2 runs -> 1,
a fade one run fewer, every colour the same. Not yet measured in game (perf tickpace).
2. Scan addon rows' UIParent child lists (cfbce2d2, card 2026-12-18-scan-kids-list.md):
BuildManagedListStep 11.2 KB/s (+8.6 since 12-07) was ~6 fresh {UIParent:GetChildren()} tables a round;
partsplit qbb6f weighed the round at 57.3 KB (addon frames 37.6, one top level walk 9.1, scanner 6 9.1).
ScanAddonFrames now fills one kept list a call. Measured q18bb (same step, after): addon frames 37.6 ->
0.0 KB and 0.82 -> 0.05 ms, the round 57.3 -> 9.5 KB (14 -> 12 steps: scanner 6 made 0 KB and 0.014 ms
this time, 9.1 KB before: not this fix's doing, what it is not known).
3. ScanTopLevelFrames' walk, same kept list (3441883c, card 2026-12-18-scan-top-list.md). Measured q7095:
top level frames 8.2 -> 0.0 KB (0.87 -> 0.86 ms: the cost is the per-frame work, not the table), the whole
round 57.3 -> 1.3 KB over 12 steps. Left: a normal recording to see the KB/s fall in play; the top level
walk's 0.86 ms a round (every 5 s: ~0.17 ms a second) is per-child work (Reachable, GetName, AutoPatternGroup).
Leads from the same dig, not built: PlayerFrame's secret fade runs as whole frames passes (manaSecret
keeps fadeOnly false, Frames.lua ~18111, ~0.012 ms a frame profiled, medium risk); the in-fight timer
pass finds nothing but 8 CompactPartyFrame regions put back (what resets them is not known);
UpdateFrames' profiler count strings (most of its 4.18 KB a call, probably, not measured).

2026-12-27 /perf (forever, normal run 09:00, city, CineMode, calm, 2 -> 39 plates, 1.572 ms a frame at 23 fps,
54.1 KB/s, not committed yet). Per second the same as 12-06's city run (36.8 vs 36.9 ms); calls ran ~1.3-1.4x slower
than in earlier runs (the PC or the game under load, cause not known). One fix:
1. The gamepad's state read only with a gamepad in use (the user: "should just be on login or reload"):
C_GamePad.GetDeviceMappedState makes a table a call, read each frame by PadState (Camera.lua) and ns.ReadPad
(Frames.lua) wherever GamePadEnable is 1, Forever's default. Now by ns.PadInUse (Core.lua): ConsolePort looked up at
login or /reload, the game's in-use event, the gamepad UI; retail by the setting, as before. Expected: up to ~19.5 KB/s
(Follow Turns' loop 11.3, Camera speed watch 8.2: inferred to be this table, its size not measured). Old way:
ns.perfOld.padRead. Offline camerarestmatrix: idle 60 frames 0 reads (120 before), in use as before. Not yet measured
in game. Not known: whether the in-use event fires on Forever with the gamepad UI off and no ConsolePort.
Timers added for the next recording: "Gamepad state read", "Quest mob read", "Plate clicks", "Shoulder Cam CVar write".
Leads, not built: a kept no by NPC kind for quest mob reads (~2.5 KB/s, a late quest line could be missed); the
Shoulder Cam's pad written less often in its glide (~0.008 ms a frame, could look stepped); drive.tilt.BarsTop kept
3 s (~0.011 ms a frame).

2026-12-27 measured (forever-1798381480, normal run 09:24, city, CineMode, calm, solo, 17 plates, 1.088 ms a frame at
33 fps, 28.5 KB/s, 3.3% frames over 5 ms), on the 09:13 code:
- Gamepad state read: no row, so no read in 120 s. All garbage 54.1 -> 28.5 KB/s against 09:00, but with 17 plates, not
39, and another character: the fix's own share isn't proven by these two.
- Shoulder Cam CVar write: ~183 in 120 s, 1.24 ms each (~0.06 ms a frame), nearly all of it the game's own SetCVar; named
on 33 of the 132 frames over 5 ms. Fewer, bigger steps stuttered (row 64), so no fix.
- Login: the seconds saved from 09:20:02 (~13 s after the load by sinceLogin) cost ~128 ms a second for 10 s
(3.9-11.4 ms a frame), then 21-34. The recording began 170 s after, so nothing names it. `/cine profiler login` built for it (ProfilerPage.lua
ArmLogin; test Tools/offline/profilerlogin.lua): the next load recorded from its first frame, 60 s, its own kind.

2026-12-27 09:41 (forever-1798382461, normal run, city, CineMode, calm, solo, 40 plates, 0.950 ms a frame at 33 fps, 32.0
KB/s, 1.1% frames over 5 ms), against 09:00 (39 plates by its end, 1.572 at 23 fps, 54.1 KB/s, 5.8%): 36.8 -> 31.8 ms a second.
- The gamepad read fix proven by its own two loops: CameraFollower.lua:379 11.34 -> 0.18 KB/s, Camera speed watch 8.20 -> 0:
19.4 KB/s, as expected (~19.5).
- The settings differ (this one just after the welcome's new start), so the other rows' changes aren't proven.
- Not a login run: `/cine profiler 120` typed 48 s after the load. The login cost is still unnamed.

2026-12-27 09:44, the first login run (forever-1798382698, /cine profiler login, a /reload, city, 0 -> 40 plates, 60 s: 1.869 ms a
frame at 26 fps, 89.6 KB/s, 98 frames over 5 ms, 17 over 10). The burst is CineMode coming on ~1.6-3.1 s after the load, game's
figure 92, 48, 54, 41, 29, 24 ms in its worst frames, settled by ~4 s. In the whole 60 s:
- RefreshAllPlates 22 calls, 59 ms, nearly all in the burst: every plate again each step of CineMode's fade in (plates.level, "changed").
- Detached parts walk (its own row) 42 calls, 64 ms: at its 1.5 ms budget each frame, every faded frame going down at once.
- UpdateCVars 13.2 and 7.7 ms calls: name and plate settings written together, SetCVar 22 ms in all, two of 7.2.
- BuildManagedList 7 calls, 24 ms; who asks each time not traced. UI/NodeSweep.lua's quest texts measured ahead: 80 calls, 19 ms, 8.8 KB/s.
- ~100 ms of the four worst frames in no timer of ours (92 against 38 ms in the first): not known what.
Built (not committed): the plates' first CineMode pass after a login or /reload goes to its end at once (Effects.lua ns.plates.snapUntil,
armed in Core.lua; a fight or a loading screen between zones: faded as before; ns.perfOld.plateLoadFade the old way). The frames
snapped already (startSnapUntil). Offline Tools/offline/plateloadsnap.lua: full refreshes 33 -> 3 at a 1.5 s fade, 40 plates, the same
alphas at the end. Expected ~50 ms less in the burst; not measured in game. Not done: the settings writes behind the loading
screen (yours could be saved before the game had loaded them). Left: the 7 list rebuilds, the unnamed ~100 ms.
Measured 09:58 (login recording, a /reload, forever-1798383543, 0 -> 40 plates): NOT fixed. RefreshAllPlates 27 calls 56 ms (09:44: 22, 59 ms),
all from the plates pass, 1.8-3.3 s after the load: some level began its fade after the one pass that snapped. Which one: not known (offline with the
saved settings the snap holds; the place changing or plates arriving after it don't bring it back). The run's lower average (1.869 -> 1.450 ms) is NOT
this fix: far fewer frames passes (122 -> 23). Changed: the snap lasts CineMode's first second after a load (over with a fight or CineMode's end), and a
recording counts each full redo by its cause ("plates all redone: ..."). plateloadsnap.lua: rows on 0.2 s after, 39 -> 5 redos; 2 s after, fades. Still to
measure. (tickrestmatrix failed once at 09:50 on the saved settings of the moment, with and without the snap; passes since.)
Measured 10:13 (login recording, a /reload, forever-1798384485, 0 -> 40 plates): FIXED. RefreshAllPlates 2 calls, 0 ms (27 calls 56 ms). Causes counted:
all plates 1, row QuestMobs 1, row NearbyEnemies 1, in two passes: one of the two rows came on after the first pass, the late fade of 09:58.

- Support scanners 2 and 4 (7.8 and 3.6 ms a minute in run 11, 32% and 15% of the gated scan): untouched, the biggest scan parts left. Read them before gating (2026-12-23).
- The addon-frames walk with the player's other addons on (10.4 ms a round in run 8, 14 addons): the gate's key is built (ScanAddonFrames sig) but every run with the gate had no addon walk on. One A/B with their addons (Steps.AB, /cine debug ownsync gate) settles it.

- Settings answers kept (2026-12-28, built, measured): Vitals' look values on their proxy (LowHealth.lua ns.vitalsLook, 0.25 s, let go by a
settings bump, a refresh, a theme, CineMode or the profile), ns.QuestMobsShow and ns.StyleOn for per-plate callers (Core.lua ns.FrameKept, a frame).
Replays, our own steps a second old -> new, same code (ns.perfOld vitalsLook, questKept, styleKept): fight 2,831,867 -> 1,811,417 (-36%), turn
1,097,146 -> 941,683 (-14%), street 1,024,050 -> 914,450 (-11%); every call into the game the same. keptanswers.lua; /cine debug perf cine keptanswers.
In the game (q91f9, forever, out of a fight): Vitals' edges drawing 0.283 -> 0.164 ms a frame (-42%); a call of Quest Vision's switch 2.46 -> 0.35 us, Style's
1.91 -> 0.35 us (at the turn replay's 161 + 264 calls a second: ~0.02 ms a frame at 31 fps, small).

- Unit frame parts after the mouse, faded in the steps (2026-12-28, built, not yet measured in game): a unit frame's hidden parts held or
fading after the mouse ran a whole frames pass each step (55 of 105 whole passes in forever-1798382461, 2.61 ms against 0.10 ms a cheap step).
Now ns.UpdateFadingFrames carries them (Frames.lua tickTables.StepUnitParts, the whole pass's own code, shared). Expected ~0.03 ms a frame
in a city at 33 fps, ~2.5 ms off each such frame. Old way: ns.perfOld.partsFade. Offline unitpartsfade.lua, the same moves old and new in the
real tick: levels the same within 3 frames; whole passes 251 -> 23 in CineMode, 179 -> 56 in a fight, 425 -> 13 out of CineMode.
Left: PlayerFrame faded under secret health still takes whole passes (35 of 161 in forever-1797626167).

2026-12-28 /perf (on forever-1798382461, city, 40 plates, 0.950 ms a frame), two fixes, built:
1. Raid and party scan (scanners 2 and 4, 0.518 + 0.278 ms a round solo): each part's entry looked up (ns.managedOf), not walked for. Lua steps of the
raid scan old -> new: 5 members 35,730 -> 16,670, 40 members 411,750 -> 72,790 (5.7x). Expected ~0.4 ms a round solo; a raid not measured. Old way:
ns.perfOld.raidWalk. Offline raidscanlookup.lua. Card 2026-12-28-raid-scan-lookup.md.
2. 3D portrait search (scanner 5, 0.726 ms a round): only as a unit frame's child count moved, a fight's edge, or every twelfth round. Turning replay,
login included: 60% less of its work. Expected ~0.5 ms a round. Old way: ns.perfOld.portraitWalk. Offline portraitmodels.lua. Card 2026-12-28-portrait-scan-gate.md.
Measured, forever-1798485725 (2026-12-28 14:22, city, solo, 28 rounds, 19 fps): scanner 2 518 -> 213 us a round, scanner 4 278 -> 110, scanner 5 726 -> 291;
the three 1.52 -> 0.61 ms a round (-60%). The scan parts nobody touched read about 1.1 to 1.9x slower in that run, so the real saving is if anything larger.
The raid itself still not measured. That run's total (2.322 ms a frame) isn't comparable with the 0.950 before: 19 fps against 33, calls dearer, other play.
Leads, not built: the timed plate refresh sets every plate again with nothing changed (Plates refresh step 0.036 ms a frame; ~60% of it is the setting, by
the replay; raid markers, sleep and the target's plate must be in the key; the user: waits). Plates coming and going ~0.16 ms a frame, spread over a dozen
handlers. Vitals drawn 40 times a second in fights with secret health: no fight recording since 12-03.

Minimap held by a spot near you (2026-12-28, built, not yet measured in game): a whole frames pass every 0.5 s only to ask cursor.Held again,
103 of the 203 whole passes in forever-1798485725 at 3.36 ms, ~0.15 ms a frame at its 19 fps. Now a light timer asks it (UI/NodeSweep.lua
cursor.SpotCheck), the pass woken as it lets go. On the real tick offline: 56 -> 5 passes in 30 s, 240 -> 26 in two minutes. Expected ~0.13 ms a frame
while held. Old way: ns.perfOld.spotHold. Offline spothold.lua. Card 2026-12-28-minimap-spot-check.md. Measure: "frames pass ran: woken: end: minimap
spot held" gone from the next recording by such a spot.

Fights, four fixes (2026-12-28): Cooldown Manager icons from the game's own list (cdmWalk), Range Vision's bar spells kept (rangeKept),
name rows fade only what's up (nameFadeAll), a small look in place of the 0.5 s whole frames pass (fightWatch). Old ways: ns.perfOld.<flag>.
Expected 0.2 to 0.3 ms a frame in a fight. Measured, A/B in one fight (q6cf6, forever, 4 addons, 64 fps): 0.441 -> 0.382 ms a frame; icon search
0.097 -> 0.059 ms; range scan 0.13 -> 0.09 ms, 7.0 -> 0.6 KB; whole passes 2.53 -> 0.86 a second, passes and looks 0.0718 -> 0.0524 ms a frame.
Less than expected: the whole of us was only 0.44 ms there. Name fades not timed alone. Cards 2026-12-28-cooldown-icon-walk, -range-spells-kept, -name-row-fade, -fight-frames-pass.

## Ruled out

- Support/ElvUI.lua's fade hook and scanner (2026-12-28, code not changed). In game (q8231, forever, solo, ElvUI the only UI suite, 77.7 fps,
  Cinematic 0.430 ms a frame): its scan part 105 us a round, 13 rounds in 60 s, 0.0003 ms a frame; own-alpha hook 1.09 us a call; plate hook
  1.75 us a call, 2 calls. The fade hook itself wasn't exercised there (no frame hidden). Replayed on ElvUI's own code (elvuicost.lua): it
  restarts only on frames whose own alpha we hold (target, target of target, pet), 13.8 a second solo and 17.1 in a raid of 40; ElvUI's code
  and ours together 0.3 to 0.8 ms a SECOND. Skipping the second alpha write would save a part of that. Tools/tests/elvui-cost.md.

- Skipping the detached parts walk for roots walked before and unchanged (fix 22's
  other half): a part that ignores its parent's alpha by its XML template, made under
  a root after its last walk, has no SetIgnoreParentAlpha call to mark the root and
  would stay up while it's faded. The user, 2026-11-30: "No, keep walking".

- GetCombatShownFrames' per-row ticks as its cost (fix 6, 2026-11-22 14:11).

- Kept child/region lists in the frames list scan (BuildManagedListStep's issue
  reporter and top-level looks; fix 36h): 20.4 -> 22.9 KB a round in bench
  qb0e7, no gain; reverted (the user, 2026-12-03).

- Minimap sweep garbage (~410 B a point): the game's tooltip tables; only
  sweeping less often would cut it (2026-11-05).

- A player's diff taken as written (Dylan.diff, 2026-12-23): the 20-30 Hz throttle on the tick, putting the tick to sleep, a deferred quest refresh and a combat restore. Measured, not guessed: a CineMode switch costs about 1.6 s of CPU once (fade work), a pull about 1.4 s over a 20 s fight, no quest-icon function in the top 25 of a deep run. The costs were the every-frame own-alpha loop and the rescan walks.

- Comparing a before and after across recordings (2026-12-23): runs 8 and 9 had 14 and 2 addons loaded, so "355 to 22 ms" was a smaller UI as much as the gate. Take a before/after in one session with one switch (Steps.AB in Dev/TestSteps.lua) and the analyzer warns when the addon sets differ.

2026-12-29 /perf (forever-1798548152, normal, CineMode, fights, 86 fps, 0.763 ms a frame): the frame a pull starts in. All five pulls
in the worst frames: ours 25-55 ms, the game's 6.5-14.9 (why they differ is not known). The game lays its bottom stack
out twice for each frame shown in it (ManagedFrameSystem.lua UpdateFrame), each layout laying the Cooldown Manager bars out too:
568 Shoulder Cam looks (0.38 ms) and 852 bar placings (0.29 ms) in 120 s, 2 to 3 exactly, bunched in those frames. Two fixes, built:
1. Shoulder Cam: one whole look a frame, then put-backs (ns.perfOld.stackLooks). Offline stack-rounds: 8 looks -> 1. Card 2026-12-29-stack-one-look.md.
2. Close the gaps: a bar left while nothing changed that frame (ns.perfOld.barRelaid). Offline cdmlayouthook: 6 placings -> 1. Card 2026-12-29-bar-placed-once.md.
Expected: over half of a pull frame by our timers, ~0.04 ms a frame on average. Measured, run qd905 (one session, at rest, 8 rounds in one frame, the game's own layout included): Shoulder Cam 44.5 -> 37.5 ms (16%), Close the gaps 49.2 -> 46.7 ms (5%). Most of what is left is not split up yet.
Left: the update tick in that frame (3-10 ms, ~50 small parts); the enemy name settings (2.4 ms on the first pull, must land before lockdown).

2026-12-29 fewer whole frames passes out of fights (Tools/frame-pass-plan.md), built, measured:
1. A player frame's fade out under secret health or power in the cheap steps (ns.perfOld.secretFade): it held 0, 34 and 75 of 205 to 241 passes a recording.
2. A small look (ns.CalmLook) before the pass for health, power and cooldown events (ns.perfOld.calmLook).
Offline, all of the pass, looks and steps: quest-solo 1178 -> 965 ms (462 -> 383 passes), city-walk about 3% less (269 -> 254). Cards 2026-12-29-fewer-frames-passes.md, -secret-fade-steps.md.
In game, A/B in one session (q6243, forever, Cinematic alone, standing in Stormwind): one fade 62.5 -> 4.5 ms (38 passes -> 1); twenty events that change nothing
34.8 -> 11.3 ms (20 passes -> 1). The save in real play is not measured yet.
Left out: the combat list a frame later when only the facts' stamp moved (8 of 76 recomputes, never moved an answer).
