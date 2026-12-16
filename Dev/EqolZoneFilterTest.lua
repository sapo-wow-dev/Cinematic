-- /cine debug eqolzonefilter: a player (Discord, 2026-12-16, Forever, v2.1.59,
-- with EnhanceQoL, Leatrix Plus and OpenMap) lost the minimap's blue quest
-- areas and the yellow ? of quests he doesn't follow. Suspect, read from code:
-- EnhanceQoL's "Only show quests in the current zone" (addon.db.questTrackerZoneFilter,
-- Settings/QuestZoneFilter.lua) calls C_QuestLog.RemoveQuestWatch on every
-- watched quest not on the current map and AddQuestWatch when you come back;
-- the game draws areas and ? only for watched quests. Hands off, CineMode on,
-- minimap forced up (Cinematic's holds are off then, MinimapAreasTest.lua):
--   1 before  every quest in the log (zone header, watched, on this map), the
--             watched ones outside the zone (what the filter would take); a shot.
--             No watched quest outside the zone = ONE line and the rest skip
--   2 on      the option turned on the way EnhanceQoL's checkbox does (db flag,
--             QF.Init); waits for the watch list to hold; who it removed, the
--             map's quests, Cinematic's state (up, areas and icons not held); a shot
--   3 off     the option off; the watches come back; a shot
-- Watches, the option, CineMode put back at the end or after a /reload (putBack).
-- Into CinematicDB.eqolZoneFilterTestLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local MAP_ROWS = { "minimap", "minimapheader", "minimapzone", "minimaptracking", "minimapcalendar", "minimapclock",
	"minimapaddons" }

local function Plain(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end
local function Qf()
	local addon = rawget(_G, "EnhanceQoL")
	return addon, addon and addon.QuestZoneFilter
end
local function Seen()
	if not ns.Flag(Minimap:IsVisible()) then return 0 end
	return (Plain(Minimap:GetEffectiveAlpha()) or 1) / math.max(Plain(UIParent:GetEffectiveAlpha()) or 1, 0.01)
end
local Steps = ns.TestSteps -- (CineMode on for the run: Steps.Cine; what it was is kept for putBack)
local function MapUp(r)
	local show = {}
	for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
	for _, key in ipairs(MAP_ROWS) do show[key] = true end
	r:Set("cineShow", show)
	r:Set("alwaysShowMinimap", true)
	ns.BumpSettings()
end

-- Watched quest ids, in order, and a signature that holds still when the list does.
local function Watches()
	local ids = {}
	for i = 1, C_QuestLog.GetNumQuestWatches() do
		local id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
		if id then ids[#ids + 1] = id end
	end
	table.sort(ids)
	return ids, table.concat(ids, ",")
end
-- The quests the game puts on this map (the filter's own read), as a set.
local function OnMap(qf)
	qf.ReadZone()
	local set = qf.quests
	qf.quests = nil
	return set
end
-- Every quest in the log: id -> { title, zone (its header), index }.
local function LogQuests()
	local list, zone = {}, "?"
	for i = 1, C_QuestLog.GetNumQuestLogEntries() do
		local info = C_QuestLog.GetInfo(i)
		if info then
			if info.isHeader then zone = info.title or "?"
			elseif not info.isHidden then
				list[#list + 1] = { id = info.questID, title = info.title or tostring(info.questID), zone = zone,
					world = C_QuestLog.IsWorldQuest(info.questID) }
			end
		end
	end
	return list
end
local function State(r, label)
	local _, sig = Watches()
	local state = ns.MinimapIconState and ns.MinimapIconState() or "no state"
	local mapID = C_Map.GetBestMapForUnit("player")
	local okQ, onMap = pcall(C_QuestLog.GetQuestsOnMap, Plain(mapID) or 0)
	local seen = Seen()
	r:Log(("%s: minimap seen %.2f, areas hidden %s, icons hidden %s | watched [%s] | %s on the map %s | CineMode %s"):format(
		label, seen, tostring(ns.minimapBlobsHidden == true), tostring(state:match("icons hidden (%a+)") == "true"), sig,
		okQ and type(onMap) == "table" and tostring(#onMap) or "?", tostring(mapID),
		ns.IsCineModeOn and tostring(ns.IsCineModeOn()) or "?"))
	return seen
end
local function Table(r, label, qf)
	local set = OnMap(qf)
	r:Log(label .. ": every quest in the log (watched, on this map):")
	local watched = {}
	for _, id in ipairs((Watches())) do watched[id] = true end
	for _, q in ipairs(LogQuests()) do
		r:Log(("    %s (%d) in %s | watched %s | on this map %s | world quest %s | complete %s"):format(q.title, q.id, q.zone,
			tostring(watched[q.id] == true), tostring(set and set[q.id] == true), tostring(q.world),
			tostring(C_QuestLog.IsComplete(q.id) == true)))
	end
end

local outside, removed = nil, nil -- (the watched quests off this map: id list, kept for steps 2 and 3)
local noneOutside = false

ns.TestKit.Define({
	name = "eqolzonefilter",
	key = "eqolZoneFilterTest",
	title = "EnhanceQoL zone filter vs minimap quest areas",
	about = "EnhanceQoL's 'Only show quests in the current zone' on: does it drop watches, and the minimap's areas and ? with them; hands off",
	needs = "Forever, outside a fight, a watched quest from another zone in the log; EnhanceQoL installed",
	gamepad = false,
	addons = { "EnhanceQoL" },
	settings = { "cineShow", "alwaysShowMinimap" },
	files = { "Dev/EqolZoneFilterTest.lua", "UI/NodeSweep.lua" },
	context = function()
		local addon = rawget(_G, "EnhanceQoL")
		return ("EnhanceQoL %s, zone filter %s"):format(tostring(ns.AddonUp("EnhanceQoL")),
			addon and addon.db and tostring(addon.db.questTrackerZoneFilter) or "?")
	end,
	putBack = function(extra)
		local said = {}
		local addon, qf = Qf()
		if addon and addon.db and extra.eqolFilter ~= nil then
			addon.db.questTrackerZoneFilter = extra.eqolFilter == "on"
			if qf and not InCombatLockdown() then
				pcall(qf.Init)
				pcall(qf.Refresh)
			end
			said[#said + 1] = "filter " .. extra.eqolFilter
		end
		for key, was in pairs(extra) do
			local id = tonumber(key:match("^watch:(%d+)$") or "")
			if id and was == "yes" and C_QuestLog.GetQuestWatchType(id) == nil
				and (C_QuestLog.GetLogIndexForQuestID(id) or 0) > 0 then
				C_QuestLog.AddQuestWatch(id)
				said[#said + 1] = "watch " .. id .. " on"
			end
		end
		if extra.eqolCine == false and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
			Cinematic_ToggleCineMode()
			said[#said + 1] = "CineMode off"
		end
		ns.BumpSettings()
		return #said > 0 and table.concat(said, ", ") or "nothing changed"
	end,
	steps = {
		{ key = "before", title = "the quest log and the minimap as they are", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local addon, qf = Qf()
			if not (addon and qf and addon.db) then return r:Fail("EnhanceQoL's QuestZoneFilter isn't there") end
			r:Verdict(ns.AddonUp("EnhanceQoL"), "EnhanceQoL loaded (version "
				.. tostring(C_AddOns.GetAddOnMetadata("EnhanceQoL", "Version")) .. ")")
			r:Log(("EnhanceQoL: zone filter %s, QF.active %s, pins %s, pending %s"):format(
				tostring(addon.db.questTrackerZoneFilter), tostring(qf.active),
				type(addon.db.questTrackerZonePins) == "table" and "a table" or "none", tostring(qf.Pending() ~= nil)))
			-- Everything to put back, kept before anything moves.
			r:Keep("eqolFilter", addon.db.questTrackerZoneFilter == true and "on" or "off")
			local watched = Watches()
			for _, id in ipairs(watched) do r:Keep("watch:" .. id, "yes") end
			r:Log("CineMode: " .. tostring(Steps.Cine(r, true, { keep = "eqolCine" })))
			MapUp(r)
			for _ = 1, 40 do
				if Seen() > 0.95 then break end
				r:Sleep(0.5)
			end
			r:Sleep(1.5)
			Table(r, "before", qf)
			State(r, "before")
			r:Shot("minimap up, as it is (filter " .. tostring(addon.db.questTrackerZoneFilter) .. ")", { behind = Minimap })
			-- The ones the filter would take: watched, not on this map, not a world quest, not pinned.
			local set = OnMap(qf)
			outside = {}
			for _, id in ipairs(watched) do
				if set and not set[id] and not C_QuestLog.IsWorldQuest(id) and not qf.Pinned(id) then outside[#outside + 1] = id end
			end
			r:Log(("watched %d, of them off this map and not pinned: %d%s"):format(#watched, #outside,
				#outside > 0 and (" [" .. table.concat(outside, ",") .. "]") or ""))
			if addon.db.questTrackerZoneFilter == true then
				return r:Fail("the filter is already on: the 'before' above is already filtered; run it with the option off")
			end
			if not set then return r:Fail("the filter's own map read (ReadZone) gave nothing here") end
			if #outside == 0 then
				noneOutside = true
				return r:Skip("setup not met: no watched quest outside this zone (accept and watch a quest from another zone first)")
			end
			noneOutside = false
		end },
		{ key = "on", title = "the filter on", run = function(r)
			if ns.isRetail then return r:Skip("retail") end
			if noneOutside or not outside then return r:Skip("no watched quest outside the zone (step 1)") end
			local addon, qf = Qf()
			if InCombatLockdown() then return r:Skip("in a fight") end
			-- (The checkbox's func in QuestZoneFilter.lua: the flag, then QF.Init.)
			addon.db.questTrackerZoneFilter = true
			qf.Init()
			local _, start = Watches()
			local settled = r:WaitStable(function() local _, sig = Watches() return sig ~= start end, 0.5, 8)
			r:Log("the watch list changed after the option went on: " .. tostring(settled))
			local last = ""
			r:WaitStable(function()
				local _, sig = Watches()
				local same = sig == last
				last = sig
				return same
			end, 3, 20)
			r:Sleep(1)
			removed = {}
			for _, id in ipairs(outside) do
				if C_QuestLog.GetQuestWatchType(id) == nil then removed[#removed + 1] = id end
			end
			r:Log(("filter on: QF.active %s, pending %s"):format(tostring(qf.active), tostring(qf.Pending() ~= nil)))
			Table(r, "filter on", qf)
			local seen = State(r, "filter on")
			for _, id in ipairs(removed) do
				r:Log(("  removed by the filter: %s (%d)"):format(C_QuestLog.GetTitleForQuestID(id) or "?", id))
			end
			r:Verdict(#removed > 0, ("the option took %d of %d off-zone watches (%s)"):format(#removed, #outside,
				table.concat(removed, ",")))
			r:Verdict(seen > 0.5, "Cinematic's minimap is up while it did")
			r:Verdict(ns.minimapBlobsHidden ~= true, "Cinematic isn't holding the quest areas hidden (so what's missing is the game's)")
			r:Shot("filter ON, minimap up", { behind = Minimap })
		end },
		{ key = "off", title = "the filter off, the watches back", run = function(r)
			if ns.isRetail then return r:Skip("retail") end
			if noneOutside or not outside then return r:Skip("no watched quest outside the zone (step 1)") end
			local addon, qf = Qf()
			if InCombatLockdown() then return r:Skip("in a fight") end
			addon.db.questTrackerZoneFilter = false
			qf.Init()
			pcall(qf.Refresh)
			local last = ""
			r:WaitStable(function()
				local _, sig = Watches()
				local same = sig == last
				last = sig
				return same
			end, 3, 20)
			r:Sleep(1)
			local back = 0
			for _, id in ipairs(removed or {}) do
				if C_QuestLog.GetQuestWatchType(id) ~= nil then back = back + 1 end
			end
			local seen = State(r, "filter off")
			r:Verdict(back == #(removed or {}), ("the filter off: %d of %d watches back"):format(back, #(removed or {})))
			r:Verdict(seen > 0.5 and ns.minimapBlobsHidden ~= true, "minimap up, areas not held")
			r:Shot("filter OFF, watches back, minimap up", { behind = Minimap })
		end },
	},
})
