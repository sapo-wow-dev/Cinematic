-- The eqolzonefilter test (Dev/EqolZoneFilterTest.lua) on a stand-in game with a
-- stand-in EnhanceQoL zone filter (the real one's Refresh rules, Settings/QuestZoneFilter.lua)
-- and a stand-in quest log. Three cases, Forever:
--   A  nothing watched outside the zone: ONE "setup not met" skip, steps 2 and 3 skip, watches untouched
--   B  one quest watched outside: the filter takes it off, the option off puts it back; the run
--      ends with the same watches and the option as before
--   C  the filter already on: step 1 fails (its "before" is filtered), nothing is moved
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
	local quests = { [101] = { "Wolves", "Elwynn Forest", true }, [202] = { "Far Letter", "Duskwood", false } }
	local watched = {}
	local cfg = setup(quests, watched)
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
		RemoveQuestWatch = function(id) watched[id] = nil end,
		GetQuestsOnMap = function()
			local list = {}
			for id, q in pairs(quests) do if q[3] then list[#list + 1] = { questID = id } end end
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
				watched[id] = nil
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

-- A: all watched quests on the map.
do
	local _, log, done, watched, db = Case("A none outside", function(quests, watched)
		watched[101] = true
		return {}
	end)
	Check("A: finished", done ~= nil, done)
	Check("A: one setup-not-met skip", Has(log, "SKIP before: setup not met: no watched quest outside this zone") ~= nil)
	Check("A: steps 2 and 3 skip", Has(log, "SKIP on:") ~= nil and Has(log, "SKIP off:") ~= nil)
	Check("A: watch and option untouched", watched[101] == true and db.questTrackerZoneFilter == false)
end
-- B: one quest watched in another zone.
do
	local _, log, done, watched, db = Case("B one outside", function(quests, watched)
		watched[101] = true
		watched[202] = true
		return {}
	end)
	Check("B: finished", done ~= nil, done)
	Check("B: the table names the other zone", Has(log, "Far Letter %(202%) in Duskwood | watched true | on this map false") ~= nil,
		Has(log, "Far Letter"))
	Check("B: removed by the filter named", Has(log, "removed by the filter: Far Letter %(202%)") ~= nil)
	Check("B: the option took the watch off", Has(log, "PASS on: the option took 1 of 1") ~= nil or Has(log, "the option took 1 of 1") ~= nil)
	Check("B: filter off, watch back", Has(log, "the filter off: 1 of 1 watches back") ~= nil)
	Check("B: put back at the end", watched[101] == true and watched[202] == true and db.questTrackerZoneFilter == false)
	Check("B: no Lua error", Has(log, "[Ee]rror:") == nil, Has(log, "[Ee]rror:"))
end
-- C: the filter is already on.
do
	local _, log, _, _, db = Case("C filter already on", function(_, watched)
		watched[101] = true
		return { filterOn = true }
	end)
	Check("C: step 1 stops with the filter-on line", Has(log, "the filter is already on") ~= nil)
	Check("C: option put back to on", db.questTrackerZoneFilter == true)
end
print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
