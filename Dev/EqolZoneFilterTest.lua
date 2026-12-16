-- /cine debug eqolzonefilter: a player (Discord, 2026-12-16, Forever, v2.1.59,
-- with EnhanceQoL, Leatrix Plus and OpenMap) lost the minimap's blue quest
-- areas and the yellow ? of quests he doesn't follow. Suspect, read from code:
-- EnhanceQoL's "Only show quests in the current zone" (addon.db.questTrackerZoneFilter,
-- Settings/QuestZoneFilter.lua) calls C_QuestLog.RemoveQuestWatch on every
-- watched quest not on the current map and AddQuestWatch when you come back;
-- the game draws areas and ? only for watched quests. Hands off, CineMode on,
-- minimap forced up (Cinematic's holds are off then, MinimapAreasTest.lua):
--   0 scan    (2026-12-16, read only) every log quest against the filter's zone list
--             (QF.ReadZone) and the minimap's view: its maps (best, Micro-resolved
--             parent, children), yards from you (ours, the game's), on-zone, watched,
--             super tracked, done. A candidate = off-zone for the filter, not a world
--             quest, not pinned, spot within view radius + 25 yd. None = ONE line
--             "no quest is off-zone for the filter and near you", nothing changed, the
--             rest skip. Else the candidate is watched and SUPER TRACKED (track), and
--             on/off read super tracking, watch type, inside-area, blob count, a shot.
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

local REACH = 25 -- yards past the view radius Quest areas counts a spot (NodeSweep.lua QUEST_AREA_REACH)

local function SuperId()
	local ok, id = pcall(C_SuperTrack.GetSuperTrackedQuestID)
	return ok and Plain(id) and id ~= 0 and id or nil
end
-- Where you are in world yards (x north, y west), as Dev/QuestAreaTest.lua reads it.
local function Here()
	local mapID = Plain(C_Map.GetBestMapForUnit("player"))
	if not mapID then return nil, "no map here" end
	local pos = C_Map.GetPlayerMapPosition(mapID, "player")
	if not pos then return nil, "no position on the map here" end
	local continent, world = C_Map.GetWorldPosFromMapPos(mapID, pos)
	if not (world and Plain(world.x) and Plain(world.y)) then return nil, "no world position" end
	return { map = mapID, continent = continent, x = world.x, y = world.y }
end
-- The map the filter reads: Micro maps resolved up to their parent (QF.ReadZone).
local function ZoneMap(mapID)
	for _ = 1, 8 do
		local info = C_Map.GetMapInfo(mapID)
		if not info or info.mapType ~= Enum.UIMapType.Micro or not info.parentMapID or info.parentMapID == 0 then break end
		mapID = info.parentMapID
	end
	return mapID
end
-- The maps whose quest spots are read: the best map, the filter's map, its parent, their children.
local function MapsToRead(here)
	local list, seen = {}, {}
	local function Add(id, why)
		if Plain(id) and id ~= 0 and not seen[id] then
			seen[id] = true
			list[#list + 1] = { id = id, why = why }
		end
	end
	local zone = ZoneMap(here.map)
	Add(here.map, "best map")
	Add(zone, "the filter's map")
	local info = C_Map.GetMapInfo(zone)
	if info then Add(info.parentMapID, "parent of the filter's map") end
	for _, base in ipairs({ here.map, zone }) do
		local ok, kids = pcall(C_Map.GetMapChildrenInfo, base, nil, true)
		if ok and type(kids) == "table" then
			for _, kid in ipairs(kids) do Add(kid.mapID, "child of " .. base) end
		end
	end
	return list, zone
end

-- Every quest in the log against the filter's own zone list and the minimap's view:
-- the maps that hold its spot, yards from you (ours from the spot, the game's from
-- GetDistanceSqToQuest), counted on-zone by QF.ReadZone, watched, super tracked, done.
-- Returns the best candidate (off-zone for the filter, not a world quest, not pinned, its
-- spot within the view radius + REACH; unfinished first, then nearest) or nil, and how many.
local function Scan(r, qf)
	local here, why = Here()
	if not here then
		r:Log("scan: CAN'T TELL: " .. why)
		return nil, 0
	end
	local radius = Plain(select(2, pcall(C_Minimap.GetViewRadius)))
	local set = OnMap(qf)
	local maps, zone = MapsToRead(here)
	local names = {}
	for _, m in ipairs(maps) do names[#names + 1] = m.id end
	r:Log(("scan: you are on map %d (filter reads %d), view radius %s yd (+%d reach), maps read %d: %s | the filter's list holds %s quests"):format(
		here.map, zone, radius and ("%.0f"):format(radius) or "?", REACH, #maps, table.concat(names, ","),
		set and tostring((function() local n = 0 for _ in pairs(set) do n = n + 1 end return n end)()) or "none"))
	local spots = {}
	for _, m in ipairs(maps) do
		local ok, quests = pcall(C_QuestLog.GetQuestsOnMap, m.id)
		if ok and type(quests) == "table" then
			for _, q in ipairs(quests) do
				local id = q.questID
				if Plain(id) and Plain(q.x) and Plain(q.y) then
					local cont, world = C_Map.GetWorldPosFromMapPos(m.id, CreateVector2D(q.x, q.y))
					local yards
					if world and cont == here.continent and Plain(world.x) and Plain(world.y) then
						yards = math.sqrt((world.x - here.x) ^ 2 + (world.y - here.y) ^ 2)
					end
					local s = spots[id] or { maps = {} }
					spots[id] = s
					s.maps[#s.maps + 1] = ("%d%s"):format(m.id, yards and (" %.0fyd"):format(yards) or "")
					if yards and (not s.yards or yards < s.yards) then s.yards = yards end
				end
			end
		end
	end
	local super = SuperId()
	local found = {}
	for _, q in ipairs(LogQuests()) do
		local s = spots[q.id]
		local okD, sq = pcall(C_QuestLog.GetDistanceSqToQuest, q.id)
		local game = okD and Plain(sq) and math.sqrt(sq) or nil
		local yards = game
		if s and s.yards and (not yards or s.yards < yards) then yards = s.yards end
		local onZone = set ~= nil and set[q.id] == true
		local done = C_QuestLog.IsComplete(q.id) == true
		local pinned = qf.Pinned and qf.Pinned(q.id) == true
		local near = yards ~= nil and radius ~= nil and yards <= radius + REACH
		r:Log(("    %s (%d) in %s | spot on maps [%s] | ours %s yd, game's %s yd | on-zone for the filter %s | watched %s | super tracked %s | done %s | world quest %s | pinned %s | near %s"):format(
			q.title, q.id, q.zone, s and table.concat(s.maps, "; ") or "none read", s and s.yards and ("%.0f"):format(s.yards) or "?",
			game and ("%.0f"):format(game) or "?", tostring(onZone), tostring(C_QuestLog.GetQuestWatchType(q.id) ~= nil),
			tostring(q.id == super), tostring(done), tostring(q.world), tostring(pinned), tostring(near)))
		if set and not onZone and not q.world and not pinned and near then
			found[#found + 1] = { id = q.id, title = q.title, yards = yards, done = done }
		end
	end
	table.sort(found, function(a, b)
		if a.done ~= b.done then return not a.done end
		return a.yards < b.yards
	end)
	return found[1], #found
end

-- The reads that answer "is its area drawn": super tracking, the watch, the game's
-- distance, inside its area, the POI blob count, Cinematic's holds.
local function Reads(r, label, id)
	local okIn, inside = pcall(C_Minimap.IsInsideQuestBlob, id)
	local blobFn = rawget(_G, "GetQuestPOIBlobCount")
	local okB, blobs = pcall(blobFn or error, id)
	local okD, sq = pcall(C_QuestLog.GetDistanceSqToQuest, id)
	local kind = C_QuestLog.GetQuestWatchType(id)
	r:Log(("%s: quest %d | super tracked %s | watch type %s | game's %s yd | inside its area %s | poi blobs %s | areas hidden %s | %s"):format(
		label, id, tostring(SuperId()), tostring(kind), okD and Plain(sq) and ("%.0f"):format(math.sqrt(sq)) or "?",
		okIn and tostring(inside) or "err", blobFn and (okB and tostring(blobs) or "err") or "no such function",
		tostring(ns.minimapBlobsHidden == true), ns.MinimapIconState and ns.MinimapIconState() or "no state"))
end

local outside, removed = nil, nil -- (the watched quests off this map: id list, kept for steps 3 and 4)
local target = nil -- (the scan's pick, steps 2 to 4; nil = none: they skip)

ns.TestKit.Define({
	name = "eqolzonefilter",
	key = "eqolZoneFilterTest",
	title = "EnhanceQoL zone filter vs minimap quest areas",
	about = "EnhanceQoL's 'Only show quests in the current zone' on: does it drop watches, and the minimap's areas and ? with them; hands off",
	needs = "Forever, outside a fight, a quest in the log that the filter counts off-zone but whose spot is within the minimap's view (a zone edge or map boundary); EnhanceQoL installed",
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
			-- (Filter on at the start: its own Refresh above took the off-zone watches again and holds
			-- them pending; adding them here would undo it.)
			if id and was == "yes" and extra.eqolFilter ~= "on" and C_QuestLog.GetQuestWatchType(id) == nil
				and (C_QuestLog.GetLogIndexForQuestID(id) or 0) > 0 then
				C_QuestLog.AddQuestWatch(id)
				said[#said + 1] = "watch " .. id .. " on"
			elseif id and was == "no" then
				local pending = qf and qf.Pending and qf.Pending()
				if pending then pending[id] = nil end
				if C_QuestLog.GetQuestWatchType(id) ~= nil then
					C_QuestLog.RemoveQuestWatch(id)
					said[#said + 1] = "watch " .. id .. " off"
				end
			end
		end
		-- (After the watches: taking a super tracked quest off the tracker clears its super tracking.)
		if extra.superTracked ~= nil then
			local was = extra.superTracked
			C_SuperTrack.SetSuperTrackedQuestID(was == "<nil>" and 0 or tonumber(was) or 0)
			said[#said + 1] = "super tracked " .. tostring(was)
		end
		if extra.eqolCine == false and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
			Cinematic_ToggleCineMode()
			said[#said + 1] = "CineMode off"
		end
		ns.BumpSettings()
		return #said > 0 and table.concat(said, ", ") or "nothing changed"
	end,
	steps = {
		{ key = "scan", title = "which quest the filter counts off-zone and the minimap shows", run = function(r)
			target, outside, removed = nil, nil, nil
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local addon, qf = Qf()
			if not (addon and qf and addon.db) then return r:Fail("EnhanceQoL's QuestZoneFilter isn't there") end
			r:Verdict(ns.AddonUp("EnhanceQoL"), "EnhanceQoL loaded (version "
				.. tostring(C_AddOns.GetAddOnMetadata("EnhanceQoL", "Version")) .. ")")
			r:Log(("EnhanceQoL: zone filter %s, QF.active %s, pins %s, pending %s"):format(
				tostring(addon.db.questTrackerZoneFilter), tostring(qf.active),
				type(addon.db.questTrackerZonePins) == "table" and "a table" or "none", tostring(qf.Pending() ~= nil)))
			if addon.db.questTrackerZoneFilter == true then
				-- (q2e42: it was already on, with watches pending: its 'before' would be filtered. Turned off
				-- here, the watches it holds come back; the player's "on" is kept first and put back.)
				if InCombatLockdown() then return r:Skip("in a fight") end
				r:Keep("eqolFilter", "on")
				for _, id in ipairs((Watches())) do r:Keep("watch:" .. id, "yes") end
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
				r:Log(("the filter was on: turned off for the run; watched now [%s], pending %s"):format(
					select(2, Watches()), tostring(qf.Pending() ~= nil)))
			end
			-- (Read only from here until a candidate is found.)
			local pick, count = Scan(r, qf)
			if not pick then
				return r:Skip("no quest is off-zone for the filter and near you (the full list is above): accept a quest at a zone edge or a map boundary, stand within the minimap's view of its spot, and run again")
			end
			target = pick
			r:Log(("scan: %d candidate(s); the run uses %s (%d), %.0f yd away, %s"):format(count, pick.title, pick.id, pick.yards,
				pick.done and "finished" or "unfinished"))
		end },
		{ key = "before", title = "the quest log and the minimap as they are", run = function(r)
			if not target then return r:Skip("no candidate quest (step scan)") end
			local addon, qf = Qf()
			-- Everything to put back, kept before anything moves.
			r:Keep("eqolFilter", addon.db.questTrackerZoneFilter == true and "on" or "off")
			r:Keep("superTracked", SuperId() or "<nil>")
			local watched = Watches()
			for _, id in ipairs(watched) do r:Keep("watch:" .. id, "yes") end
			r:Keep("watch:" .. target.id, C_QuestLog.GetQuestWatchType(target.id) ~= nil and "yes" or "no")
			r:Log("CineMode: " .. tostring(Steps.Cine(r, true, { keep = "eqolCine" })))
			MapUp(r)
			for _ = 1, 40 do
				if Seen() > 0.95 then break end
				r:Sleep(0.5)
			end
			r:Sleep(1.5)
			Table(r, "before", qf)
			State(r, "before")
			Reads(r, "before (your own super tracking)", target.id)
			r:Shot("minimap up, as it is (filter " .. tostring(addon.db.questTrackerZoneFilter) .. ")", { behind = Minimap })
		end },
		{ key = "track", title = "the candidate watched and super tracked", run = function(r)
			if not target then return r:Skip("no candidate quest (step scan)") end
			local _, qf = Qf()
			if InCombatLockdown() then return r:Skip("in a fight") end
			if C_QuestLog.GetQuestWatchType(target.id) == nil then C_QuestLog.AddQuestWatch(target.id) end
			C_SuperTrack.SetSuperTrackedQuestID(target.id)
			r:WaitStable(function() return SuperId() == target.id end, 1.5, 8)
			r:Sleep(1)
			Reads(r, "candidate super tracked, filter off", target.id)
			r:Verdict(SuperId() == target.id, ("the candidate %s (%d) is super tracked"):format(target.title, target.id))
			-- The ones the filter would take: watched, not on this map, not a world quest, not pinned.
			local set = OnMap(qf)
			outside = {}
			for _, id in ipairs((Watches())) do
				if set and not set[id] and not C_QuestLog.IsWorldQuest(id) and not qf.Pinned(id) then outside[#outside + 1] = id end
			end
			r:Log(("watched now, off this map and not pinned: %d [%s]"):format(#outside, table.concat(outside, ",")))
			r:Shot("candidate super tracked, minimap up, filter off", { behind = Minimap })
		end },
		{ key = "on", title = "the filter on", run = function(r)
			if ns.isRetail then return r:Skip("retail") end
			if not target or not outside then return r:Skip("no candidate quest (step scan)") end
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
			Reads(r, "filter on", target.id)
			local gone = C_QuestLog.GetQuestWatchType(target.id) == nil
			r:Log(("ANSWER on: candidate watch %s; super tracking %s (was %d)"):format(gone and "taken off" or "still on",
				tostring(SuperId() or "none"), target.id))
			r:Shot("filter ON, candidate was super tracked, minimap up", { behind = Minimap })
		end },
		{ key = "off", title = "the filter off, the watches back", run = function(r)
			if ns.isRetail then return r:Skip("retail") end
			if not target or not outside then return r:Skip("no candidate quest (step scan)") end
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
			Reads(r, "filter off", target.id)
			r:Log(("ANSWER off: candidate watch %s; super tracking %s (was %d)"):format(
				C_QuestLog.GetQuestWatchType(target.id) ~= nil and "back" or "not back", tostring(SuperId() or "none"), target.id))
			r:Shot("filter OFF, watches back, minimap up", { behind = Minimap })
		end },
	},
})
