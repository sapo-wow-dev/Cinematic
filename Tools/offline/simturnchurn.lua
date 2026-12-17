-- Turning in a crowd on the replay bench: what each plate coming or going and each new unit under the
-- mouse costs us, held by counts (not times, which swing run to run). (Lua 5.1, or Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/simturnchurn.lua
-- Plays Tools/sim/scenarios/calibrate-turn-forever (Stormwind Trade District, 40 plates, the camera turned
-- in bursts: plates come and go ~31 a second, the unit under the still mouse changes ~3 a second) with
-- the dev copy's saved settings, Cinematic's profiling on (its jobs named), and checks the 2026-12-03
-- turning fixes stay fixed:
--   - a plate given a unit is laid out by the game's own passes only (PlateLayout.lua: the added event and
--     the next frame's flush laid it out twice more, 8 KB a plate);
--   - the mouse on a new unit doesn't wake the whole frames pass (Frames.lua's wake) nor redo every
--     plate's mark (PlateParts.lua: ~40 plates an event);
--   - the raid frame styling hooks leave nameplates at once (RaidStyle.lua's memberOf);
--   - the raid marker keeper looks only at a plate just given a unit (Effects.lua);
--   - no timer a plate: the row looks' flush is one a frame (PlateRowLook.lua), combat text waits only for
--     a plate with a number on it (CombatTextStyle.lua);
--   - the quest giver look (Minimap Reveal) runs once a second of its own (QuestGlow.lua), so it still
--     brings the minimap up while turning.
-- SKIP with no recording or no saved settings on this PC. Each limit sits between the old code's and the
-- fixed code's numbers, both printed.
-- luacheck: push ignore 111 112 113
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- (`simturnchurn.lua walkturn` plays the walking and turning minute instead: /cine debug simcalturn's walk step,
-- calibrate-walkturn-forever.lua, the same fixes held while you auto-run along a street.)
local SCENARIO = ("Tools/sim/scenarios/calibrate-%s-forever.lua"):format(arg and arg[1] or "turn")
local SAVED = "C:/Program Files (x86)/World of Warcraft/_forever_/WTF/Account/LORDZEPPELIN/SavedVariables/CinematicDev.lua"
local function Exists(path)
	local f = io.open(path, "r")
	if f then f:close() end
	return f ~= nil
end
if not (Exists(SCENARIO) and Exists(SAVED)) then
	print("SKIP the turning minute or the saved settings aren't on this PC")
	print("ALL PASS (skipped)")
	return
end

local scenario = dofile(SCENARIO)
local Bench = dofile("Tools/sim/bench.lua")
local bench = Bench.New({ client = "forever", fps = 0, saved = SAVED, frameMap = Bench.FrameMap(scenario, "forever"),
	plateMap = scenario.plateMap })
-- (Whether the minimap's quest giver look found one, and when: its answers as the pass and its own loop ask.)
local ns = bench.ns
local giverFound = 0
local Givers = ns.QuestGiversRevealed
if Givers then
	local last
	ns.QuestGiversRevealed = function(...)
		local shown, names = Givers(...)
		if shown and not last then giverFound = giverFound + 1 end
		last = shown
		return shown, names
	end
end
-- (Plate layout's added event: whether it laid the plate out itself, and its garbage, by plate.)
local applies = 0
local HookAuras = ns.PlateHookAuras
ns.PlateHookAuras = function(...) applies = applies + 1 return HookAuras(...) end
-- (The layout under test needs a layout that moves something: the dev copy's saved settings may hold none
-- now, and the layout then never listens for the added event. A saved one is kept; else balanced, 2026-12-16.)
if ns.PlateLayoutActive and not ns.PlateLayoutActive() and ns.db then
	-- (Its switches too: the layout is asked only with Style, its own switch and Nameplates' Style and Show on; a saved dev copy may have them off.)
	ns.db.styleGeneral, ns.db.plateLayout, ns.db.handlePlateStyle, ns.db.handlePlates = true, true, true, true
	ns.db.plateLayoutData = { all = { parts = { cast = { y = -12.2 }, debuffs = { align = "center", to = "healthBar", gap = 5, side = "aboveleft" },
		name = { width = 0.8, inbar = true }, castIcon = { scale = 0.98 }, crowd = { center = true }, health = { y = -12.5 },
		castText = { y = -2.3 } } } }
	if ns.PlateLayoutChanged then ns.PlateLayoutChanged() end
end
local layoutEvents
for f in pairs(bench.byEvent.NAME_PLATE_UNIT_ADDED or {}) do
	if tostring(rawget(f, "_simMade")):find("PlateLayout%.lua") then layoutEvents = f end
end
local added = { calls = 0, laidOut = 0, seen = {}, again = 0, againKb = 0 }
if layoutEvents then
	local OnEvent = layoutEvents._scripts.OnEvent
	layoutEvents._scripts.OnEvent = function(self, event, unit, ...)
		if event ~= "NAME_PLATE_UNIT_ADDED" or not bench.counting then return OnEvent(self, event, unit, ...) end
		local plate = C_NamePlate.GetNamePlateForUnit(unit)
		local before = plate and added.seen[plate]
		collectgarbage("stop")
		local a0, k0 = applies, collectgarbage("count")
		OnEvent(self, event, unit, ...)
		local kb = collectgarbage("count") - k0
		collectgarbage("restart")
		added.calls = added.calls + 1
		if before then
			added.again = added.again + 1
			added.againKb = added.againKb + kb
			if applies > a0 then added.laidOut = added.laidOut + 1 end
		end
		if plate then added.seen[plate] = true end
	end
end
-- (The aura hook's AuraLook alone, through ns.Guard: the bench's Lua 5.1 has no xpcall arguments, so its Guard
-- makes a table and a closure a call (0.19 KB) that the game's doesn't.)
local auraLook = { calls = 0, kb = 0 }
local Guard, Look = ns.Guard, ns.PlateAuraLook
ns.Guard = function(fn, ...)
	if fn ~= Look or not bench.counting then return Guard(fn, ...) end
	collectgarbage("stop")
	local k0 = collectgarbage("count")
	local ok, err = pcall(fn, ...)
	if not ok then print("  error: " .. tostring(err)) end
	auraLook.kb = auraLook.kb + collectgarbage("count") - k0
	collectgarbage("restart")
	auraLook.calls = auraLook.calls + 1
end
-- (The plates pass's full runs, past its skips: FarStepChanged is asked once in each.)
local fullPasses = 0
local FarStep = ns.plates.FarStepChanged
ns.plates.FarStepChanged = function(...)
	if bench.counting then fullPasses = fullPasses + 1 end
	return FarStep(...)
end
-- (Names rows worked out: NameKeptHere's own body run, the per-frame answers' misses. The old code had no
-- answers kept: every ask ran it.)
local function UpvalueOf(fn, name)
	for k = 1, 200 do
		local n, v = debug.getupvalue(fn, k)
		if not n then return nil end
		if n == name then return v, k end
	end
end
local namesWorked = 0
do
	local asked = UpvalueOf(ns.UpdatePlates, "NameKeptHere")
	local work, at = UpvalueOf(asked, "Work")
	local real = work or asked
	local function Counting(...)
		if bench.counting then namesWorked = namesWorked + 1 end
		return real(...)
	end
	if work then
		debug.setupvalue(asked, at, Counting)
	else
		local _, k = UpvalueOf(ns.UpdatePlates, "NameKeptHere")
		debug.setupvalue(ns.UpdatePlates, k, Counting) -- (the cell the old body's own recursion shares)
	end
end
-- (Frames a plate was given a unit in: the row looks' flush is one a frame, so its timers are held to these, not
-- to plates: 0.73 a plate walking, few plates a frame, with one a frame as wanted.)
local framesWithAdd, lastAddFrame = 0, nil
local addWatch = CreateFrame("Frame")
addWatch:RegisterEvent("NAME_PLATE_UNIT_ADDED")
addWatch:SetScript("OnEvent", function()
	if bench.counting and bench.count.frames ~= lastAddFrame then
		framesWithAdd, lastAddFrame = framesWithAdd + 1, bench.count.frames
	end
end)
-- (The main tick and the Enemies in ~30 yd fade woken by plates coming and going, 2026-12-06: every one
-- woke both; now the tick only for a plate the plates pass takes (ns.plates.WakeFor), the fade only for
-- an enemy plate. SIM_OLD=1 plays it on the old ways (ns.perfOld) for the numbers to compare.)
local plateWakes = { tick = 0, near = 0 }
local NoteWake = ns.NoteLoopWake
ns.NoteLoopWake = function(label, why)
	if bench.counting and (why == "NAME_PLATE_UNIT_ADDED" or why == "NAME_PLATE_UNIT_REMOVED") then
		if label == "Update tick" then plateWakes.tick = plateWakes.tick + 1 end
		if label == "Enemies in yd fade" then plateWakes.near = plateWakes.near + 1 end
	end
	return NoteWake(label, why)
end
local listReads = 0
local NearSync = ns.plates.NearSync
ns.plates.NearSync = function(...)
	if bench.counting then listReads = listReads + 1 end
	return NearSync(...)
end
-- (Round 2, 2026-12-06: the tick's frames fades stepped alone, Duel Vision's wake only for a possible
-- duelist, one plate list for the quest icon looks, a new plate's reads once (Effects, Emote Vision, Card
-- Moments), the fight read once a tick. The minimap's alpha each frame, to hold the fades the same.)
local minimapAlphas = {}
local tickBodies = 0
local Tint = ns.UpdateTint
ns.UpdateTint = function(...) -- (once each run of the tick's whole body, the fade steps alone never)
	if bench.counting then tickBodies = tickBodies + 1 end
	return Tint(...)
end
-- (A raid look on: since 2026-12-03 Raid Style at the game's look sets no hook, and the saved settings have
-- none, so the dress never ran.)
ns.db.styleGeneral, ns.db.rfStyle, ns.db.rfTexture = true, true, "flat"
ns.BumpSettings()
local simOld = os and os.getenv and os.getenv("SIM_OLD") == "1"
-- (SIM_OLD_ONLY=<switch>: that one old way alone, to tell which change moved a number.)
local oldOnly = os and os.getenv and os.getenv("SIM_OLD_ONLY")
if oldOnly and oldOnly ~= "" then ns.perfOld = { [oldOnly] = true } end
if simOld then
	ns.perfOld = { plateTickWake = true, nearEvents = true, duelWake = true, fadeStep = true, questLooksApart = true,
		plateReads = true, fightOnce = true }
end
local minimapWatch = CreateFrame("Frame")
-- (Each fade's length: from the frame the alpha leaves where it sat to the one it gets where it goes.)
local fadeRuns, fadeFrom, fadeAt, lastAlpha = {}, nil, nil, nil
minimapWatch:SetScript("OnUpdate", function()
	if not (bench.counting and _G.Minimap) then return end
	local a = _G.Minimap:GetAlpha()
	minimapAlphas[#minimapAlphas + 1] = a
	if lastAlpha and a ~= lastAlpha and not fadeAt then
		fadeAt, fadeFrom = GetTime(), lastAlpha
	elseif fadeAt and a == lastAlpha then
		fadeRuns[#fadeRuns + 1] = ("%.2f->%.2f %.2fs"):format(fadeFrom, a, GetTime() - fadeAt)
		fadeAt = nil
	end
	lastAlpha = a
end)
bench:Play(scenario, { profile = nil, plain = false })
local fadeSteps = bench.count.profileCounts["tick: the frames' fades stepped alone"] or 0

local frames, seconds = math.max(bench.count.frames, 1), bench:Seconds()
-- Every job whose name matches, summed: runs, reads (the game's and frames'), garbage.
local function Jobs(pattern)
	local t = { runs = 0, reads = 0, kb = 0 }
	for name, job in pairs(bench.jobs) do
		if name:find(pattern) and job.runs > 0 then
			t.runs = t.runs + job.runs
			t.reads = t.reads + job.reads + job.frameReads
			t.kb = t.kb + job.kbAll
		end
	end
	return t
end
local function Made(pattern)
	local n = 0
	for key, count in pairs(bench.count.timersMade or {}) do
		if key:find(pattern) then n = n + count end
	end
	return n
end
local plateAdds = bench.count.events and bench.count.events.NAME_PLATE_UNIT_ADDED or 0
print(("played %.0f s, %d frames, %d plates given a unit"):format(seconds, frames, plateAdds))
print(("%s: the tick woken by a plate %.2f a second, the near fade %.2f, its whole plate list read %.2f"):format(
	simOld and "OLD ways" or "now", plateWakes.tick / seconds, plateWakes.near / seconds, listReads / seconds))
Check("main tick: woken by a plate coming or going under 1 a second (old: every one asleep)",
	simOld or plateWakes.tick / seconds < 1, ("%.2f a second"):format(plateWakes.tick / seconds))
Check("near fade: its whole plate list read under 1 a second turning (old: on every plate come or gone)",
	simOld or listReads / seconds < 1, ("%.2f a second"):format(listReads / seconds))

-- Plate layout: a plate seen before isn't laid out by the added event (the game's pass has, or the flush
-- will), and the event makes nothing for it. (A plate's first sight hooks it: ~64 KB once, both versions.)
Check("plate layout: the added event lays out no plate seen before (old: every one, 604 here)",
	added.again > 50 and added.laidOut == 0, ("%d of %d"):format(added.laidOut, added.again)) -- (84 walking)
Check("plate layout: the added event makes under 0.2 KB for a plate seen before (old 4.3)",
	added.again > 0 and added.againKb / added.again < 0.2, ("%.3f KB a call"):format(added.againKb / math.max(added.again, 1)))
local flush = Jobs("^loop PlateLayout%.lua")
Check("plate layout: the flush makes under 25 KB a second (old 74, fixed ~7)", flush.kb / seconds < 25,
	("%.1f KB/s"):format(flush.kb / seconds))

-- The aura hook (PlateLayout.lua's AuraLook after each RefreshList): with Debuff numbers hidden (the saved
-- settings) it made three icon lists, a closure and a comparator each, and two loop lists every refresh:
-- 1.36 KB a call in the hook's row with the bench's Guard (1.09 without), 1.4 in game (run 7c0d2c09).
local auraHook = Jobs("^Plate auras refreshed %(hook%)$")
Check("plate aura hook: AuraLook makes under 0.1 KB a call (old 1.09, fixed 0)",
	auraHook.runs > 100 and auraLook.calls > 100 and auraLook.kb / auraLook.calls < 0.1,
	("%.3f KB a call alone, %d calls; the hook's row %.3f KB a call, %d calls"):format(auraLook.kb /
	math.max(auraLook.calls, 1), auraLook.calls, auraHook.kb / math.max(auraHook.runs, 1), auraHook.runs))

-- The mouse on a new unit.
local passes = Jobs("^UpdateFrames$")
Check("frames pass: under 0.08 a frame (old 0.11: the mouse on a new unit woke it)", passes.runs / frames < 0.08,
	("%.3f a frame"):format(passes.runs / frames))
local partsEvents = Jobs("^Plate parts events$")
Check("plate marks: under 40 game reads an event (old ~124: every plate's mark redone on a mouse change)",
	partsEvents.runs > 0 and partsEvents.reads / partsEvents.runs < 40,
	("%.1f a call"):format(partsEvents.reads / math.max(partsEvents.runs, 1)))

-- Raid frame styling on nameplates.
local dress = Jobs("^Raid frame dress$")
-- (Nameplates are out before the timed dress since 2026-12-03, 6a938b40: held by the calls that are left.)
Check("raid frame dress: under 5 calls a second, nameplates never in it (old ~97: every plate)",
	dress.runs > 0 and dress.runs / seconds < 5, ("%.1f a second, %d calls"):format(dress.runs / seconds, dress.runs))
-- The game's CompactUnitFrame_UpdateName (every mouseover and soft target change) redoes only the name of a
-- frame already dressed (RaidStyle.lua's DressName): it was a whole Dress, ~33 a second on the party frame
-- walking past NPCs (2026-12-03, the walking and turning minute).
local dressName = Jobs("^Raid frame name$")
Check("raid frame dress: under 20 reads a second in whole dresses (old 331 walking, 192 turning; fixed 4, 5)",
	dressName.runs > 0 and dress.reads / seconds < 20, ("%.0f a second; the name alone %d calls, %.0f reads a second")
	:format(dress.reads / seconds, dressName.runs, dressName.reads / seconds))

-- Raid markers: only the plates given a unit.
local markers = Jobs("^timer Effects%.lua")
Check("raid markers: under 200 reads a second in Effects' timers (old ~1600: every plate per plate added)",
	markers.reads / seconds < 200, ("%.0f a second"):format(markers.reads / seconds))

-- Timers a plate.
local rowLook = Made("PlateRowLook%.lua")
Check("row looks: one timer a frame with a plate given a unit at most (old 1 a plate)", plateAdds > 0
	and rowLook <= framesWithAdd and (framesWithAdd == plateAdds or rowLook < plateAdds),
	("%d timers, %d frames with a plate added, %d plates"):format(rowLook, framesWithAdd, plateAdds))
local combatText = Made("CombatTextStyle%.lua")
Check("combat text: no timer for a plate going with no number on it (old ~600)", combatText < 20,
	("%d timers"):format(combatText))

-- The quest giver look still brings the minimap up while turning (old: 4 finds here).
Check("minimap quest giver look: still finds the giver while turning", giverFound >= 3, giverFound)

-- The plates pass (2026-12-03 round 2): plates coming and going and the mouse on a new unit woke its full
-- run ~7 times a second, ~90% of them for nothing (Effects.lua's ns.plates.WakeFor).
Check("plates pass: under 4.5 full runs a second (old 7.0: every plate coming or going woke it; fixed 3.0)",
	fullPasses / seconds < 4.5, ("%.2f a second, %d"):format(fullPasses / seconds, fullPasses))
Check("plates pass: names rows worked out under 3 a frame (old 5.0: asked again and again within a frame; fixed 2.6)",
	namesWorked / frames < 3, ("%.2f a frame"):format(namesWorked / frames))
-- What still wakes it at once (ns.plates.WakeFor), asked straight: the target's, focus's and the mouse's
-- plates, the Mouseover rows and mouse words, the elite words no more than every ELITE_WAKE, Duel Vision's
-- scan when due.
local WakeFor = ns.plates.WakeForNow or ns.plates.WakeFor -- (the answer itself: WakeFor keeps it a frame)
Check("plates pass: ns.plates.WakeFor is there", type(WakeFor) == "function")
if type(WakeFor) == "function" then
	local duels = UpvalueOf(WakeFor, "duels")
	local saved = { used = ns.factsUsed, hover = ns.hoverState.used, watching = duels and duels.watching,
		passAt = ns.plates.passAt, HW = ns.plates.HoverWanted, HNW = ns.plates.HoverNameWanted, isUnit = UnitIsUnit,
		forUnit = C_NamePlate.GetNamePlateForUnit }
	ns.factsUsed, ns.hoverState.used = {}, nil
	if duels then duels.watching = false end
	ns.plates.HoverWanted = function() return false end
	ns.plates.HoverNameWanted = function() return false end
	local plate = {}
	_G.UnitIsUnit = function(a, b) return a == b end
	local namePlates = _G.C_NamePlate
	namePlates.GetNamePlateForUnit = function(unit) return unit == "nameplate7" and plate or nil end
	local now = GetTime()
	local function Wakes(event, unit) return WakeFor(event, unit) and true or false end
	Check("wake: a plate not yours, nothing watching it: no", not Wakes("NAME_PLATE_UNIT_REMOVED", "nameplate7"))
	Check("wake: the mouse on a new unit, no Mouseover rows nor mouse words: no", not Wakes("UPDATE_MOUSEOVER_UNIT"))
	Check("wake: your target's plate: yes", Wakes("NAME_PLATE_UNIT_ADDED", "target"))
	Check("wake: your focus's plate: yes", Wakes("NAME_PLATE_UNIT_REMOVED", "focus"))
	-- (The game won't say: a secret answer.)
	local secret, isSecret = {}, _G.issecretvalue
	_G.issecretvalue = function(v) return v == secret or (isSecret and isSecret(v)) or false end
	_G.UnitIsUnit = function() return secret end
	Check("wake: the game won't say whose: yes", Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
	_G.UnitIsUnit, _G.issecretvalue = function(a, b) return a == b end, isSecret
	local hover = ns.plates.hover
	local was = hover.plate
	hover.plate = plate
	Check("wake: the plate the Mouseover fade holds: yes", Wakes("NAME_PLATE_UNIT_REMOVED", "nameplate7"))
	hover.plate = was
	ns.hoverState.used = true
	Check("wake: the mouse on a new unit with a mouse word in a rule: yes", Wakes("UPDATE_MOUSEOVER_UNIT"))
	ns.hoverState.used = nil
	ns.plates.HoverWanted = function() return true end
	Check("wake: the mouse on a new unit with the Mouseover row on: yes", Wakes("UPDATE_MOUSEOVER_UNIT"))
	ns.plates.HoverWanted = function() return false end
	ns.factsUsed = { elite28 = true }
	local rank, near = ns.EnemyNPCRank, ns.ElitesNearAny
	ns.EnemyNPCRank = function() return "elite" end
	ns.ElitesNearAny = function() return false end
	ns.plates.passAt = now
	Check("wake: elite words, an elite's plate, a pass just now: no", not Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
	ns.plates.passAt = now - 1
	Check("wake: elite words, an elite's plate coming, no pass for a second: yes",
		Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
	ns.EnemyNPCRank = function() return nil end
	Check("wake: elite words, a plate not an elite's coming: no (2026-12-06; old: yes)",
		not Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
	Check("wake: elite words, a plate going, no elite near: no (2026-12-06)",
		not Wakes("NAME_PLATE_UNIT_REMOVED", "nameplate7"))
	ns.ElitesNearAny = function() return true end
	Check("wake: elite words, a plate going with an elite near: yes", Wakes("NAME_PLATE_UNIT_REMOVED", "nameplate7"))
	ns.perfOld = { eliteWake = true }
	Check("wake: elite words, the old way: any plate coming: yes", Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
	ns.perfOld = nil
	ns.EnemyNPCRank, ns.ElitesNearAny = rank, near
	ns.factsUsed = {}
	if duels then
		duels.watching = true
		local scanAt, isPlayer, fighting = duels.scanAt, _G.UnitIsPlayer, _G.UnitAffectingCombat
		local player, inFight = true, true
		_G.UnitIsPlayer = function() return player end
		_G.UnitAffectingCombat = function() return inFight end
		duels.scanAt = now - 1
		Check("wake: Duel Vision's scan due, a player in a fight coming: yes", Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
		inFight = false
		Check("wake: Duel Vision's scan due, a player out of a fight coming: no (2026-12-06; old: yes)",
			not Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
		player = false
		Check("wake: Duel Vision's scan due, an NPC coming: no", not Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
		Check("wake: Duel Vision's scan due, a plate going, no duel shown: no",
			not Wakes("NAME_PLATE_UNIT_REMOVED", "nameplate7"))
		local secret, isSecret = {}, _G.issecretvalue
		_G.issecretvalue = function(v) return v == secret or (isSecret and isSecret(v)) or false end
		_G.UnitIsPlayer = function() return secret end
		inFight = true
		Check("wake: Duel Vision's scan due, the game won't say a player, in a fight: yes",
			Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
		inFight = false
		Check("wake: Duel Vision's scan due, the game won't say a player, out of a fight: no (the scan wants a fight)",
			not Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
		_G.UnitAffectingCombat = function() return secret end
		Check("wake: Duel Vision's scan due, the game won't say a fight either: yes",
			Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
		_G.UnitAffectingCombat = function() return inFight end
		_G.issecretvalue = isSecret
		_G.UnitIsPlayer = function() return false end
		ns.perfOld = { duelWake = true }
		Check("wake: Duel Vision's scan due, the old way: any plate: yes", Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
		ns.perfOld = nil
		duels.scanAt = now + 1
		player, inFight = true, true
		_G.UnitIsPlayer = function() return player end
		Check("wake: Duel Vision watching, its scan not due: no", not Wakes("NAME_PLATE_UNIT_ADDED", "nameplate7"))
		duels.scanAt, _G.UnitIsPlayer, _G.UnitAffectingCombat = scanAt, isPlayer, fighting
	end
	Check("wake: another event (your target changed): yes", Wakes("PLAYER_TARGET_CHANGED"))
	ns.factsUsed, ns.hoverState.used, ns.plates.passAt = saved.used, saved.hover, saved.passAt
	if duels then duels.watching = saved.watching end
	ns.plates.HoverWanted, ns.plates.HoverNameWanted = saved.HW, saved.HNW
	_G.UnitIsUnit, namePlates.GetNamePlateForUnit = saved.isUnit, saved.forUnit
end

-- Round 2 (2026-12-06), each limit between the old ways' number and the new (both printed: SIM_OLD=1).
local reads = bench.count.reads or {}
local pc = bench.count.profileCounts or {}
print(("%s: the tick's whole body %.1f a second, the fades stepped alone %.1f; woken by Duel Vision's scan %.2f a "
	.. "second; plate lists %.1f a second; UnitGUID %.0f, UnitName %.0f, UnitIsUnit %.0f, UnitClassification %.0f, "
	.. "InCombatLockdown %.0f, UnitAffectingCombat %.0f a second; full plates passes %.2f a second"):format(
	simOld and "OLD ways" or "now", tickBodies / seconds, fadeSteps / seconds,
	(pc["plates woken by: duel scan due"] or 0) / seconds, (reads["C_NamePlate.GetNamePlates"] or 0) / seconds,
	(reads.UnitGUID or 0) / seconds, (reads.UnitName or 0) / seconds, (reads.UnitIsUnit or 0) / seconds,
	(reads.UnitClassification or 0) / seconds, (reads.InCombatLockdown or 0) / seconds,
	(reads.UnitAffectingCombat or 0) / seconds, fullPasses / seconds))
if not simOld then
	Check("tick: the frames' fades stepped alone while only they move (old: the whole tick each frame)",
		fadeSteps > 0, ("%d steps"):format(fadeSteps))
	Check("tick: its whole body under 22 a second turning (old ~28)", tickBodies / seconds < 22,
		("%.1f a second"):format(tickBodies / seconds))
	Check("plates pass: Duel Vision's scan wakes it under 2 a second (old ~22: every plate coming or going)",
		(pc["plates woken by: duel scan due"] or 0) / seconds < 2,
		("%.2f a second"):format((pc["plates woken by: duel scan due"] or 0) / seconds))
	Check("plates pass: under 2.8 full runs a second turning (old 3.3 here)", fullPasses / seconds < 2.8,
		("%.2f a second"):format(fullPasses / seconds))
	Check("plate lists: under 8 a second turning (old 12.6: each quest icon look its own)",
		(reads["C_NamePlate.GetNamePlates"] or 0) / seconds < 8,
		("%.1f a second"):format((reads["C_NamePlate.GetNamePlates"] or 0) / seconds))
end
-- The minimap fades the same either way: its alpha each frame, printed for the two ways to set side by side
-- (a digest: count, sum, the alphas it went through).
do
	local sum, distinct, seen = 0, 0, {}
	for _, a in ipairs(minimapAlphas) do
		sum = sum + a
		local key = ("%.2f"):format(a)
		if not seen[key] then seen[key], distinct = true, distinct + 1 end
	end
	print(("minimap alpha: %d frames, mean %.4f, %d alphas, last %.2f; its fades: %s"):format(#minimapAlphas,
		sum / math.max(#minimapAlphas, 1), distinct, minimapAlphas[#minimapAlphas] or -1, table.concat(fadeRuns, ", ")))
end

-- Errors on the bench (the stand-in's GetFontString among them, EmoteVision.lua:1616).
local errors = 0
for key, n in pairs(bench.count.errors or {}) do
	errors = errors + n
	print("  error: " .. tostring(key))
end
Check("no errors on the bench", errors == 0, errors)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
