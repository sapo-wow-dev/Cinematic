-- /cine debug eventfacts: the rule words the game announces by event
-- (commits 096cbe9..2a83026, fix cards Tools/audits/2026-11-25-event-fact-*.md,
-- ledger Tools/tests/event-facts.md). Each word is now asked only after its
-- events (ns.AddEventFact, Frames.lua) and the place after the zone and
-- resting events (ns.placeWatch, Core.lua). This checks each cached answer
-- against the game's live one, the whole run long: a word that stays wrong
-- for over 1.2 s FAILs, with the game's events from the 3 s before (which
-- event we'd have needed). Since 2026-12-06 (the CQL audit) the state words
-- (ghost, dnd, vehicle, pet, leader, raidgroup, maxlevel, aggro,
-- shapeshifted, stealthed, warmode, sanctuary/contested, scenario, delve,
-- mythicplus) and the value words (subzone:, instance:, form:, spec:, and
-- aura: with your buffs as the run starts) too. Steps:
--   1 rest      every word and the place, cached vs live, for 6 s (hands off)
--   2 fakegroup /cine debug group party and off: group follows (hands off)
--   3 mount     YOUR ONE ACTION: mount up, then get off. mounted follows
--               IsMounted each way, PLAYER_MOUNT_DISPLAY_CHANGED counted
--   4 cost      ms per full working out now, and with every entry asked
--               again (as before the fixes) (hands off)
-- A rule naming every word is compiled for the run (the words stay read till
-- a /reload). Into CinematicDB.eventFactsTestLog. Dev copy only.
local _, ns = ...

local STALE_AFTER = 1.2 -- (the facts' 0.5 s hold + the 0.5 s settle, and the sample step)
local SAMPLE = 0.25

-- Each word: the game's answer now (live) and the facts' (cached), as strings.
local CLASSES = { "warrior", "paladin", "hunter", "rogue", "priest", "deathknight", "shaman", "mage", "warlock",
	"monk", "druid", "demonhunter", "evoker" }
local function Yes(v) return v and "on" or "off" end
local WORDS = {
	{ "class", function() local _, c = UnitClass("player") return type(c) == "string" and c:lower() or "?" end,
		function(f)
			for _, c in ipairs(CLASSES) do if f[c] == true then return c end end
			return "none"
		end },
	{ "role", function() return tostring(ns.PlayerRole() or "none") end,
		function(f) return f.tank and "TANK" or f.healer and "HEALER" or f.damage and "DAMAGER" or "none" end },
	{ "group", function() return Yes(ns.InGroup()) end, function(f) return Yes(f.group) end },
	{ "flagged", function() return Yes(ns.IsPvPFlagged()) end, function(f) return Yes(f.flagged) end },
	{ "afk", function() return Yes(ns.Flag(UnitIsAFK("player"))) end, function(f) return Yes(f.afk) end },
	{ "resting", function() return Yes(ns.Flag(IsResting())) end, function(f) return Yes(f.resting) end },
	{ "dead", function() return Yes(ns.Flag(UnitIsDeadOrGhost("player"))) end, function(f) return Yes(f.dead) end },
	{ "mounted", function() return Yes(ns.Flag(IsMounted())) end, function(f) return Yes(f.mounted) end },
	{ "casting", function()
		return Yes(ns.Flag(UnitCastingInfo("player")) or ns.Flag(UnitChannelInfo("player")))
	end, function(f) return Yes(f.casting) end },
	-- (The place: as ns.GetPlaceType worked it out before 0986748, asked now.)
	{ "place", function()
		-- (Instances before cities since 2026-12-10, as ns.GetPlaceType: q8012.)
		local onTaxi = ns.OnTaxi()
		local inInstance, kind = IsInInstance()
		if inInstance and (kind == "party" or kind == "scenario") then return "dungeon" end
		if inInstance and kind == "raid" then return "raid" end
		if inInstance and (kind == "pvp" or kind == "arena") then return "pvp" end
		if ns.IsInCity() then return not onTaxi and "city" or "none" end
		if IsResting() and not onTaxi then return "inn" end
		return "none"
	end, function() return tostring(ns.GetPlaceType() or "none") end },
}
-- (The state words and value words moved onto events 2026-12-06, the CQL
-- audit: cards Tools/audits/2026-12-06-cql-event-words.md and -axes.md.)
local function Ask(fn, ...) -- (the game's answer, nil when it errors or is secret)
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if not ok or (issecretvalue and issecretvalue(v)) then return nil end
	return v
end
local function InstanceKind()
	local _, kind, difficulty = GetInstanceInfo()
	if kind == "scenario" and difficulty == 208 then return "delve" end
	if C_ChallengeMode and Ask(C_ChallengeMode.IsChallengeModeActive) then return "mythicplus" end
	return kind == "scenario" and "scenario" or "none"
end
local function Set(set) -- (an axis's values, sorted: "a,b" or "none")
	local list = {}
	for value in pairs(set or {}) do list[#list + 1] = value end
	table.sort(list)
	return #list > 0 and table.concat(list, ",") or "none"
end
local function Axis(name) return function(f) return Set(f.axes and f.axes[name]) end end
local auraIds = {} -- (your buffs as the run starts: step rest names them)
for _, w in ipairs({
	{ "ghost", function() return Yes(Ask(UnitIsGhost, "player")) end, function(f) return Yes(f.ghost) end },
	{ "dnd", function() return Yes(Ask(UnitIsDND, "player")) end, function(f) return Yes(f.dnd) end },
	{ "vehicle", function() return Yes(Ask(UnitInVehicle, "player") or Ask(UnitHasVehicleUI, "player")) end,
		function(f) return Yes(f.vehicle) end },
	{ "pet", function() return Yes(Ask(UnitExists, "pet")) end, function(f) return Yes(f.pet) end },
	{ "leader", function() return Yes(ns.InGroup() and Ask(UnitIsGroupLeader, "player")) end,
		function(f) return Yes(f.leader) end },
	{ "raidgroup", function() return Yes(Ask(IsInRaid)) end, function(f) return Yes(f.raidgroup) end },
	{ "maxlevel", function()
		local cap = (GetMaxLevelForPlayerExpansion or GetMaxPlayerLevel or function() end)()
		local level = UnitLevel("player")
		return Yes(type(cap) == "number" and type(level) == "number" and level >= cap)
	end, function(f) return Yes(f.maxlevel) end },
	{ "aggro", function()
		local status = Ask(UnitThreatSituation, "player")
		return Yes(type(status) == "number" and status >= 2)
	end, function(f) return Yes(f.aggro) end },
	{ "shapeshifted", function()
		local _, class = UnitClass("player")
		local form = (class == "DRUID" or class == "SHAMAN" or class == "PRIEST" or class == "WARLOCK")
			and Ask(GetShapeshiftForm)
		return Yes(type(form) == "number" and form > 0)
	end, function(f) return Yes(f.shapeshifted) end },
	{ "stealthed", function() return Yes(Ask(IsStealthed)) end, function(f) return Yes(f.stealthed) end },
	{ "warmode", function() return Yes(C_PvP and Ask(C_PvP.IsWarModeActive)) end, function(f) return Yes(f.warmode) end },
	{ "zonepvp", function()
		local kind = Ask(C_PvP and C_PvP.GetZonePVPInfo or GetZonePVPInfo)
		return (kind == "sanctuary" or kind == "contested") and kind or "other"
	end, function(f) return f.sanctuary and "sanctuary" or f.contested and "contested" or "other" end },
	{ "instancekind", InstanceKind,
		function(f) return f.delve and "delve" or f.mythicplus and "mythicplus" or f.scenario and "scenario" or "none" end },
	-- (Value words: the axis's values, read by the facts as a rule names them.)
	{ "subzone:", function()
		local text = Ask(GetSubZoneText)
		return type(text) == "string" and text ~= "" and text:lower() or "none"
	end, Axis("subzone") },
	{ "instance:", function()
		local _, kind, _, _, _, _, _, id = GetInstanceInfo()
		return kind ~= "none" and type(id) == "number" and tostring(id) or "none"
	end, Axis("instance") },
	{ "form:", function()
		local list = {}
		for i = 1, (Ask(GetNumShapeshiftForms) or 0) do
			local _, active, _, id = GetShapeshiftFormInfo(i)
			if active and id then list[tostring(id)] = true end
		end
		return Set(list)
	end, Axis("form") },
	{ "spec:", function()
		local get = C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or GetSpecialization
		local info = C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo or GetSpecializationInfo
		local index = Ask(get)
		local id = index and info and Ask(info, index)
		return type(id) == "number" and tostring(id) or "none"
	end, Axis("spec") },
	{ "aura:", function()
		local list = {}
		local get = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
		for id in pairs(auraIds) do
			local ok, aura = pcall(get, id)
			if ok and aura ~= nil then list[tostring(id)] = true end
		end
		return Set(list)
	end, Axis("aura") },
}) do WORDS[#WORDS + 1] = w end
local RULE = "warrior or paladin or hunter or rogue or priest or deathknight or shaman or mage or warlock or monk"
	.. " or druid or demonhunter or evoker or tank or healer or damage or group or flagged or afk or resting or dead"
	.. " or mounted or casting or ghost or dnd or vehicle or pet or leader or raidgroup or maxlevel or aggro"
	.. " or shapeshifted or stealthed or warmode or sanctuary or contested or scenario or delve or mythicplus"
	.. " or subzone:none or instance:0 or form:0 or spec:0"

-- The game's events, the last 3 s of them (all but the noisy ones), to say
-- which one came before a stale word. Counts per event for the whole run.
local NOISE = { COMBAT_LOG_EVENT_UNFILTERED = true, UNIT_AURA = true, UNIT_POWER_UPDATE = true,
	UNIT_POWER_FREQUENT = true, UNIT_HEALTH = true, UNIT_HEALTH_FREQUENT = true, UNIT_COMBAT = true,
	NAME_PLATE_UNIT_ADDED = true, NAME_PLATE_UNIT_REMOVED = true, UPDATE_MOUSEOVER_UNIT = true,
	CURSOR_CHANGED = true, CURSOR_UPDATE = true, SPELL_UPDATE_COOLDOWN = true, ACTIONBAR_UPDATE_COOLDOWN = true,
	BAG_UPDATE_COOLDOWN = true, SPELL_UPDATE_USABLE = true, ACTIONBAR_UPDATE_USABLE = true,
	UNIT_THREAT_LIST_UPDATE = true, UNIT_THREAT_SITUATION_UPDATE = true, UNIT_FLAGS = false,
	MODIFIER_STATE_CHANGED = true, GLOBAL_MOUSE_DOWN = true, GLOBAL_MOUSE_UP = true, UNIT_MODEL_CHANGED = true,
	UPDATE_UI_WIDGET = true, UPDATE_ALL_UI_WIDGETS = true, UNIT_PORTRAIT_UPDATE = true, COMPANION_UPDATE = true }
local recorder = { list = {}, counts = {} }
local function StartRecorder()
	if recorder.frame then return end
	recorder.frame = CreateFrame("Frame")
	-- (Every event the entries and the place listen to by name, then all the
	-- rest where the client allows it.)
	for event in pairs(ns.eventFacts and ns.eventFacts.byEvent or {}) do
		pcall(recorder.frame.RegisterEvent, recorder.frame, event)
	end
	for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS",
		"PLAYER_UPDATE_RESTING" }) do
		pcall(recorder.frame.RegisterEvent, recorder.frame, event)
	end
	pcall(recorder.frame.RegisterAllEvents, recorder.frame)
	recorder.frame:SetScript("OnEvent", function(_, event, a)
		if NOISE[event] or event:find("^CHAT_MSG") then return end
		recorder.counts[event] = (recorder.counts[event] or 0) + 1
		local list = recorder.list
		list[#list + 1] = { at = GetTime(), text = a ~= nil and (event .. "(" .. tostring(a) .. ")") or event }
		if #list > 60 then table.remove(list, 1) end
	end)
end
local function StopRecorder()
	if recorder.frame then recorder.frame:UnregisterAllEvents() recorder.frame = nil end
end
local function EventsSince(at)
	local out = {}
	for _, e in ipairs(recorder.list) do
		if e.at >= at then out[#out + 1] = ("%.2f %s"):format(e.at - at, e.text) end
	end
	return #out > 0 and table.concat(out, ", ") or "none"
end

-- One comparison of every word; a word wrong for over STALE_AFTER: once,
-- a FAIL line with the events of the 3 s before. Returns the stale ones.
local watch = { since = {}, failed = {}, agreed = {}, compared = 0 }
local function Compare(r)
	local facts = ns.RuleFactsNow()
	local now = GetTime()
	watch.compared = watch.compared + 1
	for _, w in ipairs(WORDS) do
		local okLive, live = pcall(w[2])
		local okCached, cached = pcall(w[3], facts)
		live, cached = okLive and live or ("error " .. tostring(live)), okCached and cached or ("error " .. tostring(cached))
		if live == cached then
			watch.since[w[1]] = nil
			watch.agreed[w[1]] = (watch.agreed[w[1]] or 0) + 1
		else
			watch.since[w[1]] = watch.since[w[1]] or now
			if now - watch.since[w[1]] > STALE_AFTER and not watch.failed[w[1]] then
				watch.failed[w[1]] = true
				r:Fail(("%s stale %.1f s: the game says %s, the rules read %s; the game's events since 3 s before: %s")
					:format(w[1], now - watch.since[w[1]], live, cached, EventsSince(watch.since[w[1]] - 3)))
			end
		end
	end
end
local function Watch(r, seconds)
	local stop = GetTime() + seconds
	while GetTime() < stop do
		Compare(r)
		r:Sleep(SAMPLE)
	end
end
local function Snapshot(r, label)
	local facts = ns.RuleFactsNow()
	local parts = {}
	for _, w in ipairs(WORDS) do
		local okLive, live = pcall(w[2])
		local okCached, cached = pcall(w[3], facts)
		parts[#parts + 1] = ("%s %s/%s"):format(w[1], okLive and live or "error", okCached and cached or "error")
	end
	r:Log(label .. " (game/rules): " .. table.concat(parts, ", "))
end

ns.TestKit.Define({
	name = "eventfacts",
	key = "eventFactsTest",
	title = "Event rule words",
	about = "class, role, group, flags, resting, dead, mounted, casting, the place, the state words (ghost ... mythicplus)"
		.. " and the value words (subzone:, aura: ...) read on their events: cached vs the game",
	needs = "A mount, somewhere you can ride (step 3; Skip step if you can't)",
	files = { "Frames.lua", "Core.lua", "RuleAxes.lua" },
	context = function()
		local n = 0
		for _ in pairs(ns.factsUsed or {}) do n = n + 1 end
		return ("event facts: %d entries, settle %.1f s; %d words named by rules before the run"):format(
			ns.eventFacts and #ns.eventFacts.list or 0, ns.eventFacts and ns.eventFacts.settle or 0, n)
	end,
	putBack = function(extra)
		StopRecorder()
		if extra.fakeGroup ~= nil then ns.fakeGroup = extra.fakeGroup ~= "<nil>" and extra.fakeGroup or nil end
		return "event recorder off, /cine debug group as it was"
	end,
	steps = {
		{ key = "rest", title = "every word, cached vs the game, at rest",
			proven = "qa1dd 2026-11-25 Forever 2/2, 24 samples", run = function(r)
			StartRecorder()
			watch.since, watch.failed, watch.agreed, watch.compared = {}, {}, {}, 0
			local test = ns.CompileRule(RULE)
			r:Verdict(test ~= nil and ns.factsUsed.mounted and ns.factsUsed.casting and ns.factsUsed.stealthed
				and ns.factsUsed["axis:subzone"], "a rule naming every word compiled: each read (ns.factsUsed)")
			-- (Your buffs now, named as aura: values: one running out in the run
			-- is UNIT_AURA's to tell.)
			local ids = {}
			local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
			for i = 1, 8 do
				local ok, aura = pcall(get, "player", i, "HELPFUL")
				if not ok or not aura then break end
				local id = aura.spellId
				if type(id) == "number" and not (issecretvalue and issecretvalue(id)) then
					auraIds[id], ids[#ids + 1] = true, tostring(id)
				end
			end
			if #ids > 0 then
				r:Verdict(ns.CompileRule("aura:" .. table.concat(ids, ",")) ~= nil, "your buffs named: aura:" .. table.concat(ids, ","))
			else
				r:Log("no buffs on you: aura: not compared")
			end
			Snapshot(r, "start")
			Watch(r, 6)
			Snapshot(r, "after 6 s")
			local bad = {}
			for _, w in ipairs(WORDS) do if watch.failed[w[1]] then bad[#bad + 1] = w[1] end end
			r:Verdict(#bad == 0, ("%d samples, every word the game's answer (stale: %s)"):format(watch.compared,
				#bad > 0 and table.concat(bad, ", ") or "none"))
		end },
		{ key = "fakegroup", title = "/cine debug group party and off", proven = "qa1dd 2026-11-25 Forever 1/1", run = function(r)
			r:Keep("fakeGroup", ns.fakeGroup)
			local real = ns.Flag(IsInGroup()) and true or false
			ns.fakeGroup = "party"
			r:Sleep(1)
			local on = ns.RuleFactsNow().group
			ns.fakeGroup = nil
			r:Sleep(1)
			local off = ns.RuleFactsNow().group
			r:Verdict(on == true and off == real, ("group with the fake party %s, after %s (your real group: %s)")
				:format(tostring(on), tostring(off), tostring(real)))
			Watch(r, 1)
		end },
		{ key = "mount", title = "mount up, then get off", run = function(r)
			local before = recorder.counts.PLAYER_MOUNT_DISPLAY_CHANGED or 0
			local seen = { on = nil, off = nil }
			local lag = {}
			local liveAt, liveWas = GetTime(), ns.Flag(IsMounted()) and true or false
			local cachedWas = ns.RuleFactsNow().mounted
			local how = r:WaitFor("Mount up, then get off your mount", { check = function()
				Compare(r)
				local now = GetTime()
				local live = ns.Flag(IsMounted()) and true or false
				local cached = ns.RuleFactsNow().mounted
				if live ~= liveWas then liveAt, liveWas = now, live end
				if cached ~= cachedWas then
					cachedWas = cached
					if cached == live then lag[#lag + 1] = ("%s %.2f s"):format(live and "on" or "off", now - liveAt) end
				end
				if live then seen.on = true elseif seen.on then seen.off = true end
				return seen.on and seen.off and cached == false and "done"
			end })
			if how ~= "done" then
				r:Skip("not mounted and off: " .. tostring(how))
				return
			end
			local events = (recorder.counts.PLAYER_MOUNT_DISPLAY_CHANGED or 0) - before
			r:Log(("PLAYER_MOUNT_DISPLAY_CHANGED %d time(s); mounted followed IsMounted: %s"):format(events,
				#lag > 0 and table.concat(lag, ", ") or "no change seen"))
			r:Verdict(events >= 2, "the game sent PLAYER_MOUNT_DISPLAY_CHANGED mounting and getting off: " .. events)
			r:Verdict(not watch.failed.mounted, "mounted never stale over " .. STALE_AFTER .. " s")
		end },
		{ key = "cost", title = "ms per full working out", proven = "qa1dd 2026-11-25 Forever 2/2, 0.054 vs 0.064 ms", run = function(r)
			local N = 200
			local t0 = debugprofilestop()
			for _ = 1, N do ns.RefreshRuleFacts() end
			local now = (debugprofilestop() - t0) / N
			t0 = debugprofilestop()
			for _ = 1, N do
				ns.EventFactChanged()
				ns.placeWatch.fresh = false
				ns.RefreshRuleFacts()
			end
			local every = (debugprofilestop() - t0) / N
			ns.EventFactChanged()
			r:Log(("full working out: %.4f ms now, %.4f ms with every entry and the place asked again (%d each)")
				:format(now, every, N))
			-- (Both are tiny: a margin for the timer's noise.)
			r:Verdict(now <= every * 1.2 + 0.002, "asking only after events costs no more than asking every time")
			-- (The 2026-12-06 words and axes polled as before: ns.perfOld.eventWords.)
			ns.perfOld = { eventWords = true }
			t0 = debugprofilestop()
			for _ = 1, N do ns.RefreshRuleFacts() end
			local polled = (debugprofilestop() - t0) / N
			ns.perfOld = nil
			ns.EventFactChanged()
			r:Log(("full working out: %.4f ms now, %.4f ms with the 2026-12-06 words and axes polled as before")
				:format(now, polled))
			r:Verdict(now <= polled * 1.2 + 0.002, "the state and value words on events cost no more than polled")
			Watch(r, 1)
			local bad = {}
			for _, w in ipairs(WORDS) do if watch.failed[w[1]] then bad[#bad + 1] = w[1] end end
			local counts = {}
			for _, event in ipairs({ "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_UPDATE_RESTING", "PLAYER_FLAGS_CHANGED",
				"UNIT_FLAGS", "GROUP_ROSTER_UPDATE", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS",
				"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "PLAYER_SPECIALIZATION_CHANGED" }) do
				counts[#counts + 1] = event .. " " .. (recorder.counts[event] or 0)
			end
			r:Log("the game's events this run: " .. table.concat(counts, ", "))
			r:Verdict(#bad == 0, ("the whole run, %d samples: no word stale (stale: %s)"):format(watch.compared,
				#bad > 0 and table.concat(bad, ", ") or "none"))
			StopRecorder()
		end },
		-- (ns.IsInCity, eefc923c: a capital is its zone's name AND the map's zone,
		-- climbed from its floors (ns.CityMapZone), by that zone's name. Checkup
		-- 2026-12-10: each capital's area name against its map's, no travel:
		-- C_Map.GetMapInfo answers for any map. Not covered: GetRealZoneText
		-- standing there, the other half of the check.)
		{ key = "capitals", title = "each capital's area name against its maps' (no travel)", handsOff = true, seconds = 8,
			proven = "q6290 2026-12-10 retail: 12 capitals have a zone map of their name; Dalaran and Oribos only floors (now Core.lua's CITY_MAPS); same-name orphans elsewhere (Tools/tests/city-capitals.md)",
			run = function(r)
			if not (ns.CITY_AREA_IDS and C_Map and C_Map.GetMapInfo and C_Map.GetAreaInfo and ns.CityMapZone) then
				return r:Skip("no capital list or map API here")
			end
			-- Every map by name (the ids in use reach about 2,600 on retail today).
			local byName, count = {}, 0
			for id = 1, 4000 do
				local info = C_Map.GetMapInfo(id)
				if info and info.name then
					count = count + 1
					local list = byName[info.name] or {}
					byName[info.name] = list
					list[#list + 1] = { mapID = id, mapType = info.mapType, parentMapID = info.parentMapID }
				end
			end
			r:Log(("maps read: %d"):format(count))
			local SUB = { [4] = true, [5] = true, [6] = true } -- (Dungeon, Micro, Orphan: Core.lua's SUB_MAP)
			for _, area in ipairs(ns.CITY_AREA_IDS) do
				local name = C_Map.GetAreaInfo(area)
				if type(name) ~= "string" then
					r:Log(("area %d: not on this client (%s)"):format(area, type(name)))
				else
					local zones, others = {}, {}
					for _, info in ipairs(byName[name] or {}) do
						local line = ("%s type %s parent %s"):format(info.mapID, tostring(info.mapType), tostring(info.parentMapID))
						if info.mapType == 3 then zones[#zones + 1] = info else others[#others + 1] = line end
					end
					r:Log(("area %d %q: zone maps %d, other maps of its name: %s"):format(area, name, #zones,
						#others > 0 and table.concat(others, "; ") or "none"))
					-- (Each zone map's floors climb back to its name: what IsInCity asks standing there.)
					local wrong = {}
					for _, zone in ipairs(zones) do
						local kids = C_Map.GetMapChildrenInfo and C_Map.GetMapChildrenInfo(zone.mapID, nil, true) or {}
						local floors = 0
						for _, kid in ipairs(kids) do
							if SUB[kid.mapType] then
								floors = floors + 1
								local climbed, at = ns.CityMapZone(kid.mapID)
								if climbed ~= name then
									wrong[#wrong + 1] = ("%d %q climbs to %s %s"):format(kid.mapID, tostring(kid.name), tostring(at), tostring(climbed))
								end
							elseif kid.mapType == 3 then
								-- (A zone inside it: standing there, the map's zone is that one, not the capital.)
								r:Log(("  zone map %d has a zone map inside: %d %q (IsInCity there: %s)"):format(zone.mapID,
									kid.mapID, tostring(kid.name), kid.name == name and "yes" or "no, by its own name"))
							end
						end
						r:Log(("  zone map %d (parent %s): %d floors and rooms"):format(zone.mapID, tostring(zone.parentMapID), floors))
					end
					-- (A sub-map of the capital's name that isn't under a zone of that name.)
					for _, info in ipairs(byName[name] or {}) do
						if SUB[info.mapType] then
							local climbed, at = ns.CityMapZone(info.mapID)
							if climbed ~= name then
								wrong[#wrong + 1] = ("%d (its own name) climbs to %s %s"):format(info.mapID, tostring(at), tostring(climbed))
							end
						end
					end
					r:Verdict(#zones > 0 and #wrong == 0, ("%s: a zone map of its name (%d), every floor climbs to it%s"):format(
						name, #zones, #wrong > 0 and (": no, " .. table.concat(wrong, "; ")) or ""))
				end
			end
		end },
	},
})
