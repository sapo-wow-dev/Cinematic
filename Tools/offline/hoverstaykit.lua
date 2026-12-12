-- /cine debug bookgroup 4 5 (a Hover Group's own stay time) on the style
-- lab's real-layout stand-in, through the kit with pretend time (offline, Lua
-- 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/hoverstaykit.lua [log] < /dev/null
-- The stand-in mouse goes where the box asks. The run finishes with no FAIL,
-- and the player's groups and times are put back. With no quest tracked: the
-- first in the log is tracked for the run; with an empty log the micro menu
-- stands in (q673f, 2026-12-12, skipped on a character with none). Then the mouse
-- slipping off the tracker must FAIL the step: it can't pass by accident.
-- luacheck: push ignore 111 112 113 121 122 142 143 212 431
local F = dofile("Tools/style-lab/frames.lua")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Find(log, pattern)
	local out = {}
	for _, line in ipairs(log or {}) do
		if line:find(pattern, 1, true) then out[#out + 1] = line end
	end
	return out
end

local function RunClient(client)
	print("== " .. client)
	local now, timers, cx = 100, {}, 900
	local case, watched, micro = "tracker", true, nil
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow)
		F.SetUISize(2133, 1200)
		F.Install(wow)
		rawset(_G, "CreateFontFamily", false)
		-- (A slider's value set runs its script, as the game's does.)
		local set = wow.Methods.SetValue
		wow.Methods.SetValue = function(self, value, ...)
			if set then set(self, value, ...) end
			local changed = self:GetScript("OnValueChanged")
			if changed then changed(self, value) end
		end
		GetTime = function() return now end
		GetCursorPosition = function() return cx, 100 end
		IsMouselooking = function() return false end
		GetMouseFoci = function() return { case == "empty" and cx == 100 and micro or nil } end
		C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + (delay or 0), fn = fn } end
		C_Timer.NewTicker = function(every, fn)
			local ticker = {}
			function ticker:Cancel() self.off = true end
			function ticker:IsCancelled() return self.off == true end
			local function Tick()
				if ticker.off then return end
				fn(ticker)
				C_Timer.After(every, Tick)
			end
			C_Timer.After(every, Tick)
			return ticker
		end
		InCombatLockdown = function() return false end
		UnitAffectingCombat = function() return false end
		UnitIsDeadOrGhost = function() return false end
		UnitIsDead = function() return false end
		UnitIsGhost = function() return false end
		ChatEdit_GetActiveWindow = function() return nil end
		GetBindingKey = function() return nil end
	end)
	Minimap.GetZoom, Minimap.GetZoomLevels = function() return 0 end, function() return 6 end
	if ns.MakeLazyPages then ns.MakeLazyPages("hoverstaykit") end
	ns.noRealLayout = true -- (the page's layout: the Menu Lab)
	local db = ns.db
	db.handleFrames = true
	ns.MarkChatHolders = function() end
	ns.IsChatActive = function() return false end
	ns.EditModeActive = function() return false end
	ns.OnTaxi = function() return false end
	-- The tracker, the micro menu and the bags, as faded frames of their rows.
	local tracker = ObjectiveTrackerFrame or CreateFrame("Frame", "ObjectiveTrackerFrame", UIParent)
	local section = CreateFrame("Frame", nil, tracker)
	C_QuestLog.GetNumQuestLogEntries = function() return case == "empty" and 0 or 2 end
	C_QuestLog.GetInfo = function(i) return i == 1 and { isHeader = true, questID = 0 } or { questID = 77 } end
	C_QuestLog.AddQuestWatch = function(id) watched = id == 77 end
	C_QuestLog.RemoveQuestWatch = function() watched = false end
	for _, frame in ipairs({ tracker, section }) do
		frame.IsVisible = function() return watched end
		frame.IsShown = frame.IsVisible
		frame.GetRect = function() return 50, 50, 200, 400 end
		frame.GetLeft, frame.GetBottom = function() return 50 end, function() return 50 end
		frame.GetRight, frame.GetTop = function() return 250 end, function() return 450 end
		frame.GetEffectiveScale = function() return 1 end
		frame.IsMouseOver = function() return cx >= 50 and cx <= 250 end
	end
	tracker.GetChildren = function() return section end
	local held = {}
	for _, spec in ipairs({ { "quests", tracker }, { "micro" }, { "bags" }, { "xp" } }) do
		local frame = spec[2] or CreateFrame("Frame", "CineTest" .. spec[1], UIParent)
		held[spec[1]] = { alpha = 0 }
		if spec[1] ~= "quests" then
			frame.IsVisible = function() return true end
			frame.IsShown = frame.IsVisible
			frame.IsMouseOver = function() return frame == micro and case == "empty" and cx == 100 end
		end
		if spec[1] == "micro" then micro = frame end
		frame.GetEffectiveAlpha = function() return held[spec[1]].alpha end
		for i = #ns.managed, 1, -1 do
			if ns.managed[i].frame == frame or ns.HoverRowFor(ns.managed[i]) == spec[1] then table.remove(ns.managed, i) end
		end
		ns.managed[#ns.managed + 1] = { frame = frame, name = frame:GetName(), group = spec[1], row = spec[1], alpha = 0 }
	end
	-- (An action bar, for its group's Hover reach on the page.)
	ns.managed[#ns.managed + 1] = { frame = CreateFrame("Frame", "CineTestBar", UIParent), name = "CineTestBar",
		group = "bars", row = "mainbar", alpha = 0 }
	local on, slip = false, false
	ns.IsCineModeOn = function() return on end
	Cinematic_ToggleCineMode = function() on = not on ns.lastCinematic = on end
	Screenshot = function() end
	ns.PadTestBoxHide = function() end
	ns.PadTestBox = function(text)
		text = tostring(text)
		-- (A second after it asks, as a hand would.)
		local to = text:find("Put the mouse on a", 1, true) and 100
			or (text:find("Now move the mouse", 1, true)
				or slip and text:find("Leave the mouse where it is", 1, true)) and 900
		if to then C_Timer.After(1, function() cx = to end) end
	end
	local open = ns.OpenOptions
	ns.OpenOptions = function(page, ...)
		open(page, ...)
		local frame = ns.PageCanvas(page) and ns.PageCanvas(page).content
		while frame do
			frame:Show()
			frame = frame:GetParent()
		end
	end
	-- (The step's own frame, timing every frame drawn.)
	local made, create = {}, CreateFrame
	CreateFrame = function(...)
		local frame = create(...)
		if select("#", ...) == 1 then made[#made + 1] = frame end
		return frame
	end
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.05
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			table.sort(due, function(a, b) return a.at < b.at end)
			for _, timer in ipairs(due) do pcall(timer.fn) end
			-- (The real pass says which rows the mouse holds; the fade is stood in.)
			ns.UpdateFrames(on, 0.05)
			local rows = on and ns.HoverRowsNow() or {}
			for row, each in pairs(held) do
				local step = 0.05 / (rows[row] and ns.FadeInTime() or ns.FadeOutTime())
				each.alpha = math.max(0, math.min(1, each.alpha + (rows[row] and step or -step)))
			end
			for _, frame in ipairs(made) do
				local update = frame:GetScript("OnUpdate")
				if update then pcall(update, frame, 0.05) end
			end
		end
	end
	local mine = { { name = "Mine", members = { "quests" }, triggers = {}, stay = 25 } }
	db.hoverGroups, db.mouseoverHold = mine, 5
	for _, each in ipairs({ "tracker", "untracked", "empty", "slip" }) do
		local bad = each == "slip"
		case, slip, cx, watched = each, bad, 900, each == "tracker" or bad
		print("-- " .. each)
		CinematicDB.bookGroupTestLog = nil
		ns.HandleSlash("debug bookgroup " .. (each == "tracker" and "full 4 5" or "full 5"))
		Advance(120)
		local log = CinematicDB.bookGroupTestLog
		local done = Find(log, "DONE: ")[1]
		if bad then
			Check("the mouse slipping off FAILs it", #Find(log, "FAIL") > 0, done)
		else
			Check("finished, no FAIL", done and done:find(" 0 fail", 1, true) ~= nil, done)
			Check("no step skipped", #Find(log, "SKIP") == 0)
			Check("the mouse step's five checks ran", #Find(log, "verdict PASS stay: ") == 5, #Find(log, "verdict PASS stay: "))
			Check("the right frame asked for", #Find(log, "the mouse goes on: " .. (each == "empty" and "micro menu" or "quest tracker")) == 1)
			Check("tracked only as it was before", watched == (each == "tracker"), watched)
			if arg and arg[1] == "log" or not (done and done:find(" 0 fail", 1, true)) then
				for _, line in ipairs(log or {}) do print("   | " .. line) end
			end
		end
		Check("the player's groups and time are back", db.hoverGroups == mine and mine[1].stay == 25 and db.mouseoverHold == 5)
	end
end

RunClient("forever")
RunClient("retail")
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
