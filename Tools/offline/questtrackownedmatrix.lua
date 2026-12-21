-- Nearby Dots turns the Tracking menu's Track Quest POIs off while a search has the minimap: whether
-- the box is back at your next login, however the search ended (fix card
-- Tools/audits/2026-12-21-quest-track-owed.md):
--   python -I Tools/offline/run.py Tools/offline/questtrackownedmatrix.lua < /dev/null
-- before: the box before the search. ended: the search finished; finished, then you unticked the box
-- yourself; cut by a /reload or logout with the game keeping the box on, or not keeping it; the same
-- during Reset Settings; the game crashed (nothing of ours is saved). list: the tracking list readable
-- at the next login, or only at the one after.
-- luacheck: ignore 111 112 113 121 122 212
local load = dofile("Tools/offline/load.lua")

local box, listReady = true, true

-- One login: a fresh addon over the saved character table and the box as it is.
local function Login(saved)
	local timers = {}
	CinematicCharDB = saved
	local ns, wow = load("forever", "CinematicDev.toc", function()
		CinematicCharDB = saved
		Minimap.SetIconScale = Minimap.SetIconScale or function() end
		GetMouseFoci = function() return { WorldFrame } end
		GetMouseFocus = function() return WorldFrame end
		C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
		Enum.MinimapTrackingFilter = Enum.MinimapTrackingFilter or {}
		Enum.MinimapTrackingFilter.QuestPOIs = 65536
		C_Minimap.GetNumTrackingTypes = function() return listReady and 1 or 0 end
		C_Minimap.GetTrackingFilter = function() return { filterID = 65536 } end
		C_Minimap.GetTrackingInfo = function() return { name = "Track Quest POIs", active = box } end
		C_Minimap.SetTracking = function(_, on) box = on end
	end)
	local function Run()
		for _ = 1, 5 do
			local due = timers
			timers = {}
			for _, fn in ipairs(due) do pcall(fn) end
		end
	end
	wow.Fire("PLAYER_ENTERING_WORLD")
	Run()
	return ns, Run
end

local function Copy(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in pairs(t) do c[k] = Copy(v) end
	return c
end

-- A search under way, the minimap parked (as sweepparkmatrix.lua sets it up).
local function Search(ns)
	local points = { { "TOPRIGHT", UIParent, "TOPRIGHT", -10, -12 } }
	rawset(Minimap, "ClearAllPoints", function() points = {} end)
	rawset(Minimap, "SetPoint", function(_, p, rel, rp, x, y) points[#points + 1] = { p, rel, rp, x, y } end)
	rawset(Minimap, "GetPoint", function(_, i)
		local p = points[i or 1]
		if p then return p[1], p[2], p[3], p[4], p[5] end
	end)
	rawset(Minimap, "GetNumPoints", function() return #points end)
	rawset(Minimap, "AdjustPointsOffset", function(_, x, y)
		for _, p in ipairs(points) do p[4], p[5] = p[4] + x, p[5] + y end
	end)
	rawset(Minimap, "GetLeft", function() return 1500 end)
	rawset(Minimap, "GetBottom", function() return 700 end)
	rawset(Minimap, "GetWidth", function() return 198 end)
	rawset(Minimap, "GetRect", function() return 1500, 700, 198, 198 end)
	rawset(Minimap, "GetEffectiveScale", function() return 1 end)
	rawset(Minimap, "GetEffectiveAlpha", function() return 0 end)
	rawset(Minimap, "IsVisible", function() return true end)
	rawset(Minimap, "IsMouseOver", function() return false end)
	IsMouselooking = function() return false end
	IsMouseButtonDown = function() return false end
	GetCursorPosition = function() return 500, 400 end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	local now = GetTime
	GetTime = function() return now() + 100 end -- (past the wait after a login)
	ns.IsGatheringTrackingOn = function() return true end
	ns.RowOnNow = function() return true end
	local entry = { frame = Minimap, name = "Minimap", baseAlpha = 1, group = "minimap", alpha = 0 }
	for i = #ns.managed, 1, -1 do
		if ns.managed[i].frame == Minimap then table.remove(ns.managed, i) end
	end
	table.insert(ns.managed, entry)
	ns.managedVersion = (ns.managedVersion or 0) + 1
	ns.ParkFullSize(entry)
	ns.StartCursorSweepForTest(false)
	local driver = ns.cursorSweepDriver
	local step = driver and driver:GetScript("OnUpdate")
	for _ = 1, 3 do
		if step and driver:IsShown() then step(driver, 0.016) end
	end
	assert(ns.MinimapSweepBusy(), "the search didn't start: " .. tostring(ns.MinimapSweepState()))
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "quest-track-owed",
	dims = {
		{ "before", { "on", "off" } },
		{ "ended", { "finished", "unticked", "cut-saved", "cut-unsaved", "reset-unsaved", "crash" } },
		{ "list", { "ready", "late" } },
	},
	cell = function(c)
		box, listReady = c.before == "on", true
		-- (The once-only repair already done, so "before=off" is your own choice: questpoismatrix.lua.)
		local ns, Run = Login({ questPOIsRepaired = true })
		local onDisk = Copy(CinematicCharDB) -- (what a crash leaves: the last write)
		Search(ns)
		local during = box
		if c.ended == "finished" or c.ended == "unticked" then
			ns.EndCursorSweep("the search's end")
			Run()
			if c.ended == "unticked" then box = false end
			ns.EndCursorSweep("logging out")
			onDisk = Copy(CinematicCharDB)
		elseif c.ended == "crash" then
			box = during
		else
			if c.ended == "reset-unsaved" then
				ns.Reload = function() end
				ns.ResetAddon(true)
			end
			ns.EndCursorSweep("logging out")
			onDisk = Copy(CinematicCharDB)
			if c.ended ~= "cut-saved" then box = during end
		end
		listReady = c.list == "ready"
		Login(Copy(onDisk))
		if not listReady then
			listReady = true
			Login(Copy(CinematicCharDB))
		end
		return "box " .. (box and "on" or "off") .. " at your next login"
	end,
	pins = {
		{ "before=on", "box on at your next login" },
		{ "before=off", "box off at your next login" },
		{ "ended=unticked", "box off at your next login" },
		{ "ended=crash", "box off at your next login" },
	},
})
