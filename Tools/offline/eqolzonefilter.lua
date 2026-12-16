-- The eqolzonefilter test (Dev/EqolZoneFilterTest.lua) on a stand-in game with a
-- stand-in EnhanceQoL zone filter (the real one's Refresh rules, Settings/QuestZoneFilter.lua)
-- and a stand-in quest log (spots in yards, super tracking: RemoveQuestWatch on the super
-- tracked quest clears it, as the real game did, ledger Tools/tests/quest-area-reveal.md run 6).
-- Cases, Forever:
--   A  no quest off-zone for the filter and near you (the off-zone one is 900 yd away): the scan
--      step skips with ONE "no quest is off-zone for the filter and near you" line, the rest skip,
--      nothing changed (watches, super tracking, option)
--   B  an off-zone quest 120 yd away, watched: it is super tracked, the filter takes its watch off
--      and (stand-in) its super tracking with it, the option off puts the watch back; the run ends
--      with the same watches, super tracking (another quest) and option as before
--   B2 the same quest NOT watched and nothing super tracked: ends unwatched and nothing super tracked
--   C  the filter already on (q2e42): turned off for the run, the run goes on, the option is back on
--      at the end
--   python -I Tools/offline/run.py Tools/offline/eqolzonefilter.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

local superNow = nil
local function Case(name, setup)
	print("== " .. name)
	local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function() end)
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	local now = 100
	local timers = {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(_, fn) return { Cancel = function() end } end
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.1
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			for i = #due, 1, -1 do due[i].fn() end
		end
	end
	Screenshot = function() end
	local cine = true
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	ns.AddonUp = function() return true end
	-- The quest log: id -> { title, zone, onMap }; the watch list.
	local quests = { [101] = { "Wolves", "Elwynn Forest", true, 300 }, [202] = { "Far Letter", "Duskwood", false, 120 } }
	local watched = {}
	superNow = nil
	local cfg = setup(quests, watched)
	superNow = cfg.super
	C_SuperTrack = {
		GetSuperTrackedQuestID = function() return superNow or 0 end,
		SetSuperTrackedQuestID = function(id) superNow = id ~= 0 and id or nil end,
	}
	C_Minimap.GetViewRadius = function() return 233 end
	C_Minimap.IsInsideQuestBlob = function() return false end
	CreateVector2D = CreateVector2D or function(x, y) return { x = x, y = y } end
	Enum = Enum or {}
	Enum.UIMapType = Enum.UIMapType or { Micro = 5 }
	C_Map.GetPlayerMapPosition = function() return { x = 0.5, y = 0.5 } end
	C_Map.GetWorldPosFromMapPos = function() return 1, { x = 0, y = 0 } end
	C_Map.GetMapInfo = function() return { mapType = 3, parentMapID = 0 } end
	C_Map.GetMapChildrenInfo = function() return {} end
	local order = {}
	for id in pairs(quests) do order[#order + 1] = id end
	table.sort(order)
	C_QuestLog = {
		GetNumQuestLogEntries = function() return #order + 2 end,
		GetInfo = function(i)
			-- (headers: Elwynn first, Duskwood third, as the log lists them)
			if i == 1 then return { isHeader = true, title = "Elwynn Forest" } end
			if i == 2 then return { questID = 101, title = "Wolves" } end
			if i == 3 then return { isHeader = true, title = "Duskwood" } end
			if i == 4 then return { questID = 202, title = "Far Letter" } end
		end,
		IsWorldQuest = function() return false end,
		IsComplete = function() return false end,
		GetTitleForQuestID = function(id) return quests[id] and quests[id][1] end,
		GetLogIndexForQuestID = function(id) return quests[id] and 1 or 0 end,
		GetNumQuestWatches = function()
			local n = 0
			for _ in pairs(watched) do n = n + 1 end
			return n
		end,
		GetQuestIDForQuestWatchIndex = function(i)
			local ids = {}
			for id in pairs(watched) do ids[#ids + 1] = id end
			table.sort(ids)
			return ids[i]
		end,
		GetQuestWatchType = function(id) return watched[id] and 1 or nil end,
		AddQuestWatch = function(id) watched[id] = true end,
		RemoveQuestWatch = function(id)
			watched[id] = nil
			if superNow == id then superNow = nil end -- (the game: no watch, no super tracking)
		end,
		GetDistanceSqToQuest = function(id) return quests[id][4] ^ 2, true end,
		GetQuestsOnMap = function(map)
			local list = {}
			if map == 1429 then
				for id, q in pairs(quests) do if q[3] then list[#list + 1] = { questID = id, x = 0.5, y = 0.5 } end end
			end
			return list
		end,
	}
	C_Map.GetBestMapForUnit = function() return 1429 end
	-- The stand-in filter: the real one's rules in miniature.
	local pending = {}
	local qf = { active = false }
	qf.Pinned = function() return false end
	qf.Pending = function() return next(pending) and pending or nil end
	qf.ReadZone = function()
		qf.quests = {}
		for _, q in ipairs(C_QuestLog.GetQuestsOnMap(1429)) do qf.quests[q.questID] = true end
	end
	qf.Refresh = function()
		qf.ReadZone()
		if not qf.active then qf.quests = nil end
		for id in pairs({ [101] = 1, [202] = 1 }) do
			if watched[id] and qf.active and not qf.quests[id] then
				pending[id] = true
				C_QuestLog.RemoveQuestWatch(id)
			end
		end
		for id in pairs(pending) do
			if not qf.active then watched[id] = true pending[id] = nil end
		end
	end
	local db = { questTrackerZoneFilter = cfg.filterOn or false }
	qf.Init = function()
		qf.active = db.questTrackerZoneFilter == true
		qf.Refresh()
	end
	EnhanceQoL = { db = db, QuestZoneFilter = qf }
	qf.active = db.questTrackerZoneFilter == true
	local before = {}
	for id in pairs(watched) do before[#before + 1] = id end
	table.sort(before)

	ns.HandleSlash("debug eqolzonefilter")
	Advance(150)
	local log = CinematicDB.eqolZoneFilterTestLog
	local done = Has(log, "DONE: ") or Has(log, "STOPPED")
	return ns, log, done, watched, db, before, cine
end

-- A: the only off-zone quest is far away.
do
	local _, log, done, watched, db = Case("A none near", function(quests, watched)
		quests[202][4] = 900
		watched[101] = true
		watched[202] = true
		return { super = 101 }
	end)
	Check("A: finished", done ~= nil, done)
	local stop = Has(log, "SKIP scan: no quest is off%-zone for the filter and near you")
	Check("A: ONE stop line", stop ~= nil)
	local n = 0
	for _, line in ipairs(log or {}) do if line:find("verdict SKIP scan: no quest is off%-zone for the filter and near you") then n = n + 1 end end
	Check("A: said once", n == 1, n)
	Check("A: the full list is in the log", Has(log, "Far Letter %(202%) in Duskwood | spot on maps %[none read%]") ~= nil, Has(log, "Far Letter"))
	Check("A: the later steps skip", Has(log, "SKIP before:") ~= nil and Has(log, "SKIP track:") ~= nil
		and Has(log, "SKIP on:") ~= nil and Has(log, "SKIP off:") ~= nil)
	Check("A: nothing changed", watched[101] == true and watched[202] == true and db.questTrackerZoneFilter == false
		and superNow == 101)
end
-- B: an off-zone quest 120 yd away, watched; something else super tracked first.
do
	local _, log, done, watched, db = Case("B near, watched", function(quests, watched)
		watched[101] = true
		watched[202] = true
		return { super = 101 }
	end)
	Check("B: finished", done ~= nil, done)
	Check("B: the table names the other zone", Has(log, "Far Letter %(202%) in Duskwood | spot on maps %[none read%]") ~= nil,
		Has(log, "Far Letter"))
	Check("B: candidate chosen", Has(log, "the run uses Far Letter %(202%), 120 yd away") ~= nil)
	Check("B: super tracked before the filter", Has(log, "PASS track: the candidate Far Letter %(202%) is super tracked") ~= nil)
	Check("B: removed by the filter named", Has(log, "removed by the filter: Far Letter %(202%)") ~= nil)
	Check("B: super tracking gone with the watch", Has(log, "ANSWER on: candidate watch taken off; super tracking none %(was 202%)") ~= nil,
		Has(log, "ANSWER on"))
	Check("B: filter off, watch back", Has(log, "the filter off: 1 of 1 watches back") ~= nil)
	Check("B: put back at the end", watched[101] == true and watched[202] == true and db.questTrackerZoneFilter == false
		and superNow == 101, superNow)
	Check("B: no Lua error", Has(log, "[Ee]rror:") == nil, Has(log, "[Ee]rror:"))
end
-- B2: the same quest not watched, nothing super tracked.
do
	local _, log, done, watched, db = Case("B2 near, not watched", function(quests, watched)
		watched[101] = true
		return {}
	end)
	Check("B2: finished", done ~= nil, done)
	Check("B2: removed by the filter named", Has(log, "removed by the filter: Far Letter %(202%)") ~= nil)
	Check("B2: put back: unwatched, nothing super tracked", watched[101] == true and watched[202] == nil
		and db.questTrackerZoneFilter == false and superNow == nil, tostring(superNow))
	Check("B2: no Lua error", Has(log, "[Ee]rror:") == nil, Has(log, "[Ee]rror:"))
end
-- C: the filter is already on.
do
	local _, log, _, watched, db = Case("C filter already on", function(_, watched)
		watched[101] = true
		return { filterOn = true }
	end)
	Check("C: turned off for the run", Has(log, "the filter was on: turned off for the run") ~= nil)
	Check("C: the run went on", Has(log, "the run uses Far Letter %(202%)") ~= nil)
	Check("C: option put back to on", db.questTrackerZoneFilter == true)
	Check("C: the candidate's watch put back (off)", watched[202] == nil and watched[101] == true)
	Check("C: no Lua error", Has(log, "[Ee]rror:") == nil, Has(log, "[Ee]rror:"))
end
print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
