-- /cine debug boatprobe: what the game tells an addon about a boat or
-- zeppelin (Tools/tests/boat-cards.md). Stand on a dock or tower before it
-- comes in, click It's here as it arrives, ride it, click I got off. Recorded
-- the whole way: every event's name, NPC speech, NPC plates (the crew),
-- vignettes, zone words and your place once a second. Friendly NPC plates are
-- on for the run and put back after. Into CinematicDB.boatProbeTestLog.
-- Runs 1-3 (dock, ride, messages, loop) are proven. Run 4: fast (a mount and a
-- fall must not look like a boat), aboard (the place-speed rules still and walking on a moving deck,
-- with the vehicle reads, area points and guild roster zone once aboard). Dev copy only.
local _, ns = ...
local C_VignetteInfo, C_AreaPoiInfo = _G.C_VignetteInfo, _G.C_AreaPoiInfo
local GetServerTime = _G.GetServerTime

local CVARS = { "nameplateShowAll", "nameplateShowFriends", "nameplateShowFriendlyNPCs" }
local SPEECH = {
	CHAT_MSG_MONSTER_SAY = true, CHAT_MSG_MONSTER_YELL = true, CHAT_MSG_MONSTER_EMOTE = true,
	CHAT_MSG_RAID_BOSS_EMOTE = true,
}
local ZONES = { ZONE_CHANGED = true, ZONE_CHANGED_INDOORS = true, ZONE_CHANGED_NEW_AREA = true,
	PLAYER_ENTERING_WORLD = true, LOADING_SCREEN_ENABLED = true, LOADING_SCREEN_DISABLED = true }

-- A value as log text, secret or not.
local function S(value)
	if issecretvalue and issecretvalue(value) then return "secret" end
	return tostring(value)
end

local function N(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return tonumber(value)
end

-- A read as log text: "error" when it throws.
local function Read(fn, ...)
	if not fn then return "none" end
	local ok, value = pcall(fn, ...)
	return ok and S(value) or "error"
end

-- Where you are, in every way an addon can ask. Returns the line, north, west.
local function Place()
	local north, west, height, instance
	local ok, a, b, c, d = pcall(UnitPosition, "player")
	if ok then north, west, height, instance = a, b, c, d end
	local spot = "none"
	local map
	ok, map = pcall(C_Map.GetBestMapForUnit, "player")
	if ok and N(map) then
		local got, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
		if got and pos then
			local x, y = pos.x, pos.y
			if N(x) and N(y) then spot = ("%.4f,%.4f"):format(x, y) else spot = "secret" end
		end
	end
	local line = ("map=%s at=%s world=%s,%s,%s inst=%s speed=%s taxi=%s sub=%q"):format(S(map), spot,
		S(north), S(west), S(height), S(instance), Read(GetUnitSpeed, "player"), Read(UnitOnTaxi, "player"),
		Read(GetMinimapZoneText))
	return line, N(north), N(west)
end

local record -- (the run's recorder, kept across its two steps)

local function NewRecord(r)
	local rec = { began = GetTime(), events = {}, seen = {}, frame = CreateFrame("Frame") }
	local function T() return GetTime() - rec.began end
	local function Say(text) r:Log(("t=%.1f %s"):format(T(), text)) end
	rec.T, rec.Say = T, Say

	function rec.Unit(unit, how)
		if type(unit) ~= "string" then return end
		local ok, guid = pcall(UnitGUID, unit)
		if not ok or not guid then return end
		if issecretvalue and issecretvalue(guid) then
			rec.secretUnits = (rec.secretUnits or 0) + 1
			return
		end
		local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
		if kind ~= "Creature" and kind ~= "Vehicle" and kind ~= "GameObject" then return end
		if rec.seen[guid] then return end
		rec.seen[guid] = true
		Say(("npc (%s) %s id=%s name=%s"):format(how, kind, id, Read(UnitName, unit)))
	end

	function rec.Vignettes()
		if not (C_VignetteInfo and C_VignetteInfo.GetVignettes) then return end
		local ok, list = pcall(C_VignetteInfo.GetVignettes)
		if not ok or type(list) ~= "table" then return end
		local names = {}
		for _, guid in ipairs(list) do
			local got, info = pcall(C_VignetteInfo.GetVignetteInfo, guid)
			names[#names + 1] = got and info and S(info.name) or "?"
		end
		local text = table.concat(names, "; ")
		if text ~= rec.vignettes then
			rec.vignettes = text
			Say("vignettes: " .. #names .. " " .. text)
		end
	end

	rec.frame:SetScript("OnEvent", function(_, event, a1, a2)
		local seen = rec.events[event]
		if not seen then
			seen = { count = 0, times = {} }
			rec.events[event] = seen
		end
		seen.count = seen.count + 1
		seen.times[(seen.count - 1) % 6 + 1] = T()
		if SPEECH[event] then
			Say(("%s from=%s: %s"):format(event, S(a2), S(a1)))
		elseif ZONES[event] then
			Say(event .. " " .. Place())
		elseif event == "NAME_PLATE_UNIT_ADDED" then
			rec.Unit(a1, "plate")
		elseif event == "UPDATE_MOUSEOVER_UNIT" then
			rec.Unit("mouseover", "mouseover")
		elseif event == "PLAYER_TARGET_CHANGED" then
			rec.Unit("target", "target")
		elseif event == "VIGNETTES_UPDATED" or event == "VIGNETTE_MINIMAP_UPDATED" then
			rec.Vignettes()
		end
	end)
	pcall(rec.frame.RegisterAllEvents, rec.frame)

	local lastNorth, lastWest, lastAt, lastLine
	rec.ticker = C_Timer.NewTicker(1, function()
		local line, north, west = Place()
		local moved = 0
		if north and west and lastNorth then
			moved = math.sqrt((north - lastNorth) ^ 2 + (west - lastWest) ^ 2) / math.max(T() - lastAt, 0.1)
		end
		lastNorth, lastWest, lastAt = north, west, T()
		if line ~= lastLine then
			lastLine = line
			Say(("place moved=%.1f yd/s %s"):format(moved, line))
		end
	end)
	return rec
end

-- Each event heard in the last `back` seconds, with its latest times.
local function Heard(rec, back)
	local names = {}
	for event, seen in pairs(rec.events) do
		local recent = {}
		for _, at in ipairs(seen.times) do
			if rec.T() - at <= back then recent[#recent + 1] = at end
		end
		if #recent > 0 then
			table.sort(recent)
			for i = 1, #recent do recent[i] = ("%.1f"):format(recent[i]) end
			names[#names + 1] = ("%s x%d [%s]"):format(event, seen.count, table.concat(recent, " "))
		end
	end
	table.sort(names)
	return names
end

local function Dump(rec, label, back)
	local names = Heard(rec, back)
	rec.Say(("events %s: %d names"):format(label, #names))
	for i = 1, #names, 4 do
		rec.Say("  " .. table.concat(names, " | ", i, math.min(i + 3, #names)))
	end
end

local function Stop()
	if not record then return end
	record.frame:UnregisterAllEvents()
	record.ticker:Cancel()
	record = nil
end

-- The loop test (run 2): is a boat's loop the same every time? Ride one and
-- stay aboard, nothing to click. A passenger's speed reads 0, so "under way"
-- is your place changing faster than MOVE_YD a second; "docked" is it
-- staying put for STILL_FOR seconds. Every departure and stop is stamped (the
-- first still sample before a stop, the first moving one at a departure), the
-- loading screen is held out, and it ends after WANT departures.
local MOVE_YD, STILL_YD, STILL_FOR, WANT, GIVE_UP = 3, 0.5, 4, 4, 240
local loop, listener

local function StopLoop()
	if loop then
		loop.ticker:Cancel()
		loop.frame:UnregisterAllEvents()
		loop = nil
	end
	if listener then
		listener:UnregisterAllEvents()
		listener = nil
	end
end

local function NewLoop(r, want)
	local lp = { began = GetTime(), state = "unknown", dep = {}, stops = {}, loads = {}, moveRuns = 0, want = want or WANT }
	local function T() return GetTime() - lp.began end
	function lp.Say(text) r:Log(("t=%.1f %s"):format(T(), text)) end
	lp.frame = CreateFrame("Frame")
	lp.frame:RegisterEvent("LOADING_SCREEN_ENABLED")
	lp.frame:RegisterEvent("LOADING_SCREEN_DISABLED")
	lp.frame:SetScript("OnEvent", function(_, event)
		if event == "LOADING_SCREEN_ENABLED" then
			lp.loading = true
			lp.loads[#lp.loads + 1] = { on = T() }
			lp.Say("loading screen on")
		else
			lp.loading = false
			lp.last = nil -- (the places read during it are junk)
			lp.resumeAt = GetTime() + 1
			local load = lp.loads[#lp.loads]
			if load then load.off = T() end
			lp.Say("loading screen off " .. Place())
		end
	end)
	function lp.Tick()
		if lp.loading or (lp.resumeAt and GetTime() < lp.resumeAt) then return end
		local ok, a, b = pcall(UnitPosition, "player")
		local north, west = ok and N(a), ok and N(b)
		if not (north and west) then return end
		local at = T()
		local last = lp.last
		lp.last = { north = north, west = west, at = at }
		if not last or at - last.at < 0.1 then return end
		local rate = math.sqrt((north - last.north) ^ 2 + (west - last.west) ^ 2) / (at - last.at)
		if rate >= MOVE_YD then
			lp.stillSince = nil
			lp.moveRuns = lp.moveRuns + 1
			lp.firstMove = lp.firstMove or last.at
			if lp.moveRuns >= 2 and lp.state ~= "moving" then
				if lp.state == "still" then
					local n = #lp.dep + 1
					lp.dep[n] = { at = lp.firstMove, server = GetServerTime() - math.floor(at - lp.firstMove + 0.5) }
					lp.Say(("DEPART #%d (left at t=%.1f, server %d) %s"):format(n, lp.firstMove, lp.dep[n].server, Place()))
				else
					lp.Say("under way when the run began: not counted")
				end
				lp.state = "moving"
			end
		elseif rate < STILL_YD then
			lp.moveRuns, lp.firstMove = 0, nil
			lp.stillSince = lp.stillSince or last.at
			if at - lp.stillSince >= STILL_FOR and lp.state ~= "still" then
				lp.state = "still"
				lp.stops[#lp.stops + 1] = { at = lp.stillSince, after = #lp.dep }
				lp.Say(("STOP after #%d (still since t=%.1f) %s"):format(#lp.dep, lp.stillSince, Place()))
			end
		end
	end
	-- What the box says under its words: crossings finished (a stop after a
	-- departure), the one under way, or the wait at a dock.
	function lp.Status()
		local done = 0
		for _, st in ipairs(lp.stops) do
			if st.after >= 1 then done = done + 1 end
		end
		local what
		if lp.state == "still" then
			what = #lp.dep >= 1 and "at a dock, waiting for it to leave" or "at the dock, waiting for the first departure"
		else
			what = ("crossing %d is under way"):format(#lp.dep)
		end
		return ("Crossings finished: %d of %d. Now: %s."):format(done, lp.want, what)
	end
	-- Why it is over, or nil.
	function lp.Done()
		if lp.state == "still" and #lp.dep >= lp.want then return "all crossings seen" end
		if lp.state == "still" and lp.stillSince and T() - lp.stillSince >= GIVE_UP then
			return ("still for %d s: did the boat stop leaving, or did you get off?"):format(GIVE_UP)
		end
	end
	lp.ticker = C_Timer.NewTicker(0.5, lp.Tick)
	return lp
end

-- The crossings, the waits at the docks and the loops, and whether the same
-- crossing and the same wait come out the same each time.
local function Summarize(r, lp, reason)
	lp.Say("finished: " .. reason)
	local cross, dwell = {}, {}
	for i, dep in ipairs(lp.dep) do
		local stop
		for _, s in ipairs(lp.stops) do
			if s.after == i then stop = s break end
		end
		if stop then
			cross[i] = stop.at - dep.at
			local text = ", no loading screen"
			for _, l in ipairs(lp.loads) do
				if l.on >= dep.at and l.on <= stop.at then
					text = (", loading screen +%.1f s for %.1f s"):format(l.on - dep.at, (l.off or l.on) - l.on)
					break
				end
			end
			lp.Say(("crossing #%d: %.1f s%s"):format(i, cross[i], text))
			if lp.dep[i + 1] then
				dwell[i] = lp.dep[i + 1].at - stop.at
				lp.Say(("dock wait after #%d: %.1f s"):format(i, dwell[i]))
			end
		end
	end
	for i = 1, #lp.dep - 2 do
		lp.Say(("loop from departure #%d to #%d: %.1f s"):format(i, i + 2, lp.dep[i + 2].at - lp.dep[i].at))
	end
	r:Verdict(#lp.dep >= WANT, ("%d departures seen (wanted %d)"):format(#lp.dep, WANT))
	local function Same(a, b, within, what)
		if a and b then
			r:Verdict(math.abs(a - b) <= within, ("%s: %.1f s and %.1f s, within %d s"):format(what, a, b, within))
		else
			r:Skip(what .. ": not seen twice")
		end
	end
	Same(cross[1], cross[3], 2, "the same crossing, first and third")
	Same(cross[2], cross[4], 2, "the same crossing, second and fourth")
	Same(dwell[1], dwell[3], 3, "the same wait at a dock, first and third")
end

-- The speed probe (run 4, plan Tools/boat-cards-plan.md): can an addon tell
-- you are on a transport from how fast your place changes, even walking about
-- on deck? Every 0.25 s (only while this dev test runs) it reads your world
-- speed (the place moving over the last 0.5 s), your own GetUnitSpeed, and the
-- things that must not count (falling, flying, a taxi, a vehicle), per named
-- phase. Two rules are judged: A = the place moves RULE_DIFF yd/s faster than
-- you can for RULE_FOR s, B = the place moves faster than RULE_FAST yd/s for
-- RULE_FOR s, neither while falling / flying / on a taxi / in a vehicle.
local RULE_DIFF, RULE_FAST, RULE_FOR, SAMPLE = 6, 25, 3, 0.25
local smp

-- A true / false read: a secret or an error counts as false.
local function Flag(fn, ...)
	if not fn then return false end
	local ok, value = pcall(fn, ...)
	if not ok or (issecretvalue and issecretvalue(value)) then return false end
	return value and true or false
end

local function StopSamp()
	if smp then
		smp.ticker:Cancel()
		smp.frame:UnregisterAllEvents()
		smp = nil
	end
end

-- Your own row's zone in the guild roster (what a guildmate would see).
local function GuildZone()
	if not IsInGuild() then return "not in a guild" end
	if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
	local me = UnitName("player")
	for i = 1, (GetNumGuildMembers and GetNumGuildMembers() or 0) do
		local ok, name, _, _, _, _, zone = pcall(GetGuildRosterInfo, i)
		if ok and type(name) == "string" and not (issecretvalue and issecretvalue(name)) and name:match("^[^-]+") == me then
			return S(zone)
		end
	end
	return "not in the roster list"
end

local function NewSamp(r)
	local sp = { began = GetTime(), phase = "idle", stats = {}, ring = {} }
	function sp.Say(text) r:Log(("t=%.1f %s"):format(GetTime() - sp.began, text)) end
	function sp.Stat(name)
		local st = sp.stats[name]
		if not st then
			st = { n = 0, sum = 0, secs = 0, maxWorld = 0, maxOwn = 0, maxDiff = 0, bestA = 0, bestB = 0, turn = 0,
				minPlates = 999, maxPlates = 0, vehicle = false, blocked = {} }
			sp.stats[name] = st
		end
		return st
	end
	-- The phase the samples go under; fallName: where they go while falling.
	function sp.Phase(name, fallName)
		sp.phase, sp.fallPhase, sp.runA, sp.runB = name, fallName, 0, 0
		sp.Say("PHASE " .. name)
	end
	-- From here on, the first time each rule holds is stamped.
	function sp.Arm() sp.armed, sp.ruleAAt, sp.ruleBAt = true, nil, nil end
	sp.frame = CreateFrame("Frame")
	sp.frame:RegisterEvent("LOADING_SCREEN_ENABLED")
	sp.frame:RegisterEvent("LOADING_SCREEN_DISABLED")
	sp.frame:SetScript("OnEvent", function(_, event)
		if event == "LOADING_SCREEN_ENABLED" then
			sp.loading = true
		else
			sp.loading, sp.ring, sp.lastT, sp.lastFacing = false, {}, nil, nil
			sp.resumeAt = GetTime() + 1
		end
	end)
	function sp.Tick()
		local t = GetTime()
		if sp.loading or (sp.resumeAt and t < sp.resumeAt) then return end
		local ok, a, b = pcall(UnitPosition, "player")
		local north, west = ok and N(a), ok and N(b)
		local okSpeed, speed = pcall(GetUnitSpeed, "player")
		local own = okSpeed and N(speed)
		if not (north and west and own) then return end
		local ring = sp.ring
		ring[#ring + 1] = { t = t, n = north, w = west }
		while ring[2] and t - ring[2].t >= 0.5 do table.remove(ring, 1) end
		local ref = ring[1]
		if t - ref.t < 0.5 then return end
		local world = math.sqrt((north - ref.n) ^ 2 + (west - ref.w) ^ 2) / (t - ref.t)
		local falling, flying = Flag(IsFalling), Flag(IsFlying)
		local taxi, vehicle = Flag(UnitOnTaxi, "player"), Flag(UnitInVehicle, "player")
		local blocked = falling or flying or taxi or vehicle
		local diff = math.max(0, world - own)
		local step = sp.lastT and math.min(t - sp.lastT, 1) or SAMPLE
		sp.lastT = t
		local st = sp.Stat((sp.fallPhase and falling) and sp.fallPhase or sp.phase)
		st.n, st.sum, st.secs = st.n + 1, st.sum + world, st.secs + step
		st.maxWorld, st.maxOwn, st.maxDiff = math.max(st.maxWorld, world), math.max(st.maxOwn, own), math.max(st.maxDiff, diff)
		sp.runA = (not blocked and diff >= RULE_DIFF) and (sp.runA or 0) + step or 0
		sp.runB = (not blocked and world >= RULE_FAST) and (sp.runB or 0) + step or 0
		st.bestA, st.bestB = math.max(st.bestA, sp.runA), math.max(st.bestB, sp.runB)
		if sp.armed then
			if sp.runA >= RULE_FOR and not sp.ruleAAt then sp.ruleAAt = t end
			if sp.runB >= RULE_FOR and not sp.ruleBAt then sp.ruleBAt = t end
		end
		local okFace, face = pcall(GetPlayerFacing)
		face = okFace and N(face)
		if face and sp.lastFacing then
			local d = math.abs(face - sp.lastFacing)
			if d > math.pi then d = 2 * math.pi - d end
			st.turn = st.turn + d
		end
		sp.lastFacing = face
		local plates = C_NamePlate and C_NamePlate.GetNamePlates and #(C_NamePlate.GetNamePlates() or {}) or 0
		st.minPlates, st.maxPlates = math.min(st.minPlates, plates), math.max(st.maxPlates, plates)
		if vehicle then st.vehicle = true end
		if falling then st.blocked.falling = true end
		if flying then st.blocked.flying = true end
		if taxi then st.blocked.taxi = true end
		sp.beat = (sp.beat or 0) + 1
		if sp.beat % 8 == 0 then
			sp.Say(("%s world=%.1f own=%.1f diff=%.1f falling=%s flying=%s taxi=%s vehicle=%s plates=%d"):format(
				sp.phase, world, own, diff, S(falling), S(flying), S(taxi), S(vehicle), plates))
		end
		if sp.guild and t - (sp.guildAt or -99) >= 10 then
			sp.guildAt = t
			sp.Say(("guild roster zone for you: %s | the game says: %s / %s"):format(GuildZone(), Read(GetZoneText),
				Read(GetSubZoneText)))
		end
	end
	sp.ticker = C_Timer.NewTicker(SAMPLE, sp.Tick)
	return sp
end

-- What each phase measured, and whether the rules held where they must (aboard
-- and under way) and stayed off where they must (everywhere else).
local MUST_HOLD = { ["ride-walk"] = true, ["ride-after"] = true }
local MUST_NOT = { ["boat-dock"] = true }
local ORDER = { "boat-dock", "ride-still", "ride-walk", "ride-after" }

local function SummarizeSpeeds(r, sp, lp)
	for _, name in ipairs(ORDER) do
		local st = sp.stats[name]
		if not st or st.n == 0 then
			if MUST_HOLD[name] or MUST_NOT[name] then r:Skip(name .. ": no samples") end
		else
			local flags = {}
			for k in pairs(st.blocked) do flags[#flags + 1] = k end
			table.sort(flags)
			r:Log(("%s: %.0f s, world mean %.1f max %.1f, own max %.1f, world minus own max %.1f, longest A %.1f s, longest B %.1f s, turned %.2f rad, plates %d-%d, vehicle %s, flags %s"):format(
				name, st.secs, st.sum / st.n, st.maxWorld, st.maxOwn, st.maxDiff, st.bestA, st.bestB, st.turn,
				st.minPlates, st.maxPlates, S(st.vehicle), #flags > 0 and table.concat(flags, ",") or "none"))
			if MUST_HOLD[name] then
				r:Verdict(st.bestA >= RULE_FOR, ("rule A (place moves %d yd/s faster than you, %d s) holds %s: longest %.1f s"):format(RULE_DIFF, RULE_FOR, name, st.bestA))
				r:Verdict(st.bestB >= RULE_FOR, ("rule B (place moves over %d yd/s, %d s) holds %s: longest %.1f s"):format(RULE_FAST, RULE_FOR, name, st.bestB))
			elseif MUST_NOT[name] then
				r:Verdict(st.bestA < RULE_FOR, ("rule A stays off %s: longest %.1f s"):format(name, st.bestA))
				r:Verdict(st.bestB < RULE_FOR, ("rule B stays off %s: longest %.1f s"):format(name, st.bestB))
			end
		end
	end
	local depart = lp.dep[1] and (lp.began + lp.dep[1].at)
	if depart and sp.ruleAAt then r:Log(("rule A first held %.1f s after the boat left"):format(sp.ruleAAt - depart)) else r:Log("rule A never held after the boat left") end
	if depart and sp.ruleBAt then r:Log(("rule B first held %.1f s after the boat left"):format(sp.ruleBAt - depart)) else r:Log("rule B never held after the boat left") end
end

-- The addon messages test: what the send says and what comes back to you.
local PREFIX = "CineProbe"

ns.TestKit.Define({
	name = "boatprobe",
	key = "boatProbeTest",
	title = "Boat and zeppelin probe",
	about = "what the game tells an addon as a boat or zeppelin comes in, and on the ride",
	needs = "A dock with a drop into water, a mount or travel form, and a boat or zeppelin to board while docked (about 7 minutes)",
	cvars = CVARS,
	files = { "Dev/BoatProbeTest.lua" },
	context = function() return (Place()) end,
	putBack = function(extra)
		Stop()
		StopLoop()
		for cvar, value in pairs(extra) do pcall(SetCVar, cvar, value) end
		return "friendly plate settings"
	end,
	steps = {
		{ key = "dock", title = "on the dock", proven = "boatprobe run 1 (qed4f): dock reads, no warning", run = function(r)
			for _, cvar in ipairs(CVARS) do
				r:Keep(cvar, GetCVar(cvar))
				pcall(SetCVar, cvar, "1")
			end
			r:WaitFor("Stand on a dock or zeppelin tower, before your ride comes in.",
				{ buttons = { "I'm on the dock" } })
			Stop() -- (a step run again)
			record = NewRecord(r)
			local line, north = Place()
			r:Log("dock " .. line)
			r:Verdict(north ~= nil, "your world position reads on the dock")
			local map = C_Map.GetBestMapForUnit("player")
			local info = map and C_Map.GetMapInfo(map)
			r:Log(("dock map name=%s zone=%s sub=%s"):format(info and S(info.name) or "none", Read(GetZoneText),
				Read(GetSubZoneText)))
			if map and C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap then
				local ok, list = pcall(C_AreaPoiInfo.GetAreaPOIForMap, map)
				local names = {}
				for _, id in ipairs(ok and list or {}) do
					local got, poi = pcall(C_AreaPoiInfo.GetAreaPOIInfo, map, id)
					names[#names + 1] = got and poi and S(poi.name) or "?"
				end
				r:Log("area points on this map: " .. #names .. " " .. table.concat(names, "; "))
			end
			for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
				record.Unit(ns.TestSteps.UnitOf(plate), "plate already up")
			end
			record.Vignettes()
		end },
		{ key = "ride", title = "it comes in, you ride it", proven = "boatprobe run 1 (qed4f): no signal as it comes in", run = function(r)
			if not record then record = NewRecord(r) end
			r:WaitFor("Click It's here the moment you first see it come in.", { buttons = { "It's here" } })
			record.Say("MARK it is here " .. Place())
			Dump(record, "in the 90 s before", 90)
			r:WaitFor("Board it and ride. Click I got off on the other side.", { buttons = { "I got off" } })
			record.Say("MARK got off " .. Place())
			Dump(record, "in the last 120 s", 120)
			local all = {}
			for event, seen in pairs(record.events) do all[#all + 1] = event .. " " .. seen.count end
			table.sort(all)
			for i = 1, #all, 6 do
				record.Say("all: " .. table.concat(all, " | ", i, math.min(i + 5, #all)))
			end
			record.Say("npcs with secret ids: " .. (record.secretUnits or 0))
			Stop()
		end },
		{ key = "messages", title = "addon messages to you, guild and party", proven = "boatprobe run 3 (qadd0): guild goes out and returns to you, a whisper to yourself does not", run = function(r)
			StopLoop()
			local send = C_ChatInfo and C_ChatInfo.SendAddonMessage
			r:Verdict(send ~= nil and C_ChatInfo.RegisterAddonMessagePrefix ~= nil, "the addon message calls exist")
			if not send then return end
			local ok, result = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
			r:Log(("register %s: ok=%s result=%s"):format(PREFIX, S(ok), S(result)))
			local got = {}
			listener = CreateFrame("Frame")
			listener:RegisterEvent("CHAT_MSG_ADDON")
			listener:SetScript("OnEvent", function(_, _, prefix, text, channel, sender)
				if prefix == PREFIX then got[S(text)] = ("%s from %s"):format(S(channel), S(sender)) end
			end)
			local me = UnitName("player")
			local targets = {
				{ "WHISPER", me, true },
				{ "GUILD", nil, IsInGuild() },
				{ "PARTY", nil, IsInGroup() and not IsInRaid() },
				{ "RAID", nil, IsInRaid() },
			}
			local sent = {}
			for _, t in ipairs(targets) do
				local channel, target, here = t[1], t[2], t[3]
				if here then
					local text = "probe-" .. channel
					local called, value = pcall(send, PREFIX, text, channel, target)
					sent[#sent + 1] = { channel = channel, text = text, called = called, value = value }
					r:Log(("send %s: ok=%s result=%s"):format(channel, S(called), S(value)))
				else
					r:Log("send " .. channel .. ": not tried, you are not in one")
				end
			end
			r:Sleep(3)
			for _, s in ipairs(sent) do
				local line = ("%s: sent (%s) and came back to you: %s"):format(s.channel, S(s.value), got[s.text] or "nothing")
				if s.channel == "WHISPER" then
					-- run 2 (q1c67): a whisper to yourself is not echoed back on Forever;
					-- the sharing goes by guild and party, so this is a fact, not a fail.
					r:Log("info " .. line)
				else
					r:Verdict(s.called and got[s.text] ~= nil, line)
				end
			end
			r:Log("a message reaching someone ELSE is not shown by this: only that it goes out and returns to you")
			StopLoop()
		end },
		{ key = "loop", title = "ride there and back, twice", proven = "boatprobe run 3 (qadd0): 4 crossings, same loop each time, live counter", run = function(r)
			StopLoop()
			r:WaitFor("Board a boat or zeppelin while it is docked, then stay aboard.",
				{ buttons = { "I'm aboard" } })
			loop = NewLoop(r)
			r:Log("aboard " .. Place())
			local reason = r:WaitFor(("Riding: %d crossings, about 2 minutes each with a 1 minute wait at each dock. Nothing to do: stay aboard through the %dth arrival, it ends about 4 s after the boat stops."):format(WANT, WANT),
				{ handsOff = true, check = function()
					if loop then r:Sub(loop.Status()) end
					return loop and loop.Done()
				end })
			Summarize(r, loop, S(reason))
			StopLoop()
		end },
		{ key = "fast", title = "run fast and fall", proven = "boatprobe run 4 (q18aa): both rules off in travel form and a fall", run = function(r)
			StopSamp()
			r:WaitFor("Stand on a dock, away from the edge, in your fastest way to move (a mount, or travel form).",
				{ buttons = { "Ready" } })
			smp = NewSamp(r)
			smp.Phase("fast", "fall")
			r:WaitFor("Run along the dock about 6 seconds, then jump off the edge into the water (or off any drop). Click Done after you land.",
				{ buttons = { "Done" } })
			smp.Say("fast and fall done")
			local fast, fall = smp.stats.fast, smp.stats.fall
			r:Log(("fast: world max %.1f, own max %.1f; fall: %s"):format(fast and fast.maxWorld or 0, fast and fast.maxOwn or 0,
				fall and ("%.1f s, world max %.1f"):format(fall.secs, fall.maxWorld) or "none seen (no fall)"))
			r:Verdict(fast ~= nil and fast.n > 0, "samples while moving fast")
			r:Verdict(fall ~= nil and fall.n > 0, "samples while falling (IsFalling true at some point)")
			if fast then
				r:Verdict(fast.bestA < RULE_FOR, ("rule A stays off a mount or form: longest %.1f s"):format(fast.bestA))
				r:Verdict(fast.bestB < RULE_FOR, ("rule B stays off a mount or form: longest %.1f s"):format(fast.bestB))
			end
			if fall then
				r:Verdict(fall.bestA < RULE_FOR, ("rule A stays off a fall: longest %.1f s"):format(fall.bestA))
				r:Verdict(fall.bestB < RULE_FOR, ("rule B stays off a fall: longest %.1f s"):format(fall.bestB))
			end
			StopSamp()
		end },
		{ key = "aboard", title = "speeds on the boat, still and walking", proven = "boatprobe run 4 (q18aa): rule A holds walking the deck", run = function(r)
			StopLoop()
			StopSamp()
			r:WaitFor("Board a boat or zeppelin while it is docked, then click I'm aboard.", { buttons = { "I'm aboard" } })
			smp = NewSamp(r)
			smp.guild = IsInGuild()
			smp.Phase("boat-dock")
			loop = NewLoop(r, 1)
			r:Log("aboard " .. Place())
			r:Log("vehicle reads aboard: UnitInVehicle=" .. Read(UnitInVehicle, "player") .. " UnitHasVehicleUI="
				.. Read(UnitHasVehicleUI, "player") .. " UnitControllingVehicle=" .. Read(_G.UnitControllingVehicle, "player"))
			r:Log("guild roster zone for you: " .. GuildZone() .. " | the game says: " .. Read(GetZoneText) .. " / " .. Read(GetSubZoneText))
			local map = C_Map.GetBestMapForUnit("player")
			if map and C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap then
				local ok, list = pcall(C_AreaPoiInfo.GetAreaPOIForMap, map)
				for _, id in ipairs(ok and type(list) == "table" and list or {}) do
					local got, poi = pcall(C_AreaPoiInfo.GetAreaPOIInfo, map, id)
					if got and poi then
						r:Log(("area point %s: name=%s atlas=%s at=%s,%s"):format(S(id), S(poi.name), S(poi.atlasName),
							S(poi.position and poi.position.x), S(poi.position and poi.position.y)))
					end
				end
			end
			r:WaitFor("Stand still on the deck. It leaves in under a minute.",
				{ handsOff = true, check = function() return loop.state == "moving" or loop.Done() end })
			smp.Arm()
			smp.Phase("ride-still")
			r:Prompt("It is leaving. Keep standing still for 10 seconds.", nil, nil, nil, true)
			r:Sleep(10)
			local began = GetTime()
			smp.Phase("ride-walk")
			r:WaitFor("Now walk around the deck, back and forth, until this box changes (about 15 seconds).",
				{ check = function() return GetTime() - began >= 15 or loop.loading end })
			smp.Phase("ride-after")
			local reason = r:WaitFor("Stay aboard until it docks. Nothing to do.",
				{ handsOff = true, check = function() return loop.Done() end })
			r:Log("ride over: " .. S(reason))
			SummarizeSpeeds(r, smp, loop)
			StopSamp()
			StopLoop()
		end },
	},
})
