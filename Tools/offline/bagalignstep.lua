-- /cine debug cardevents bagalign on the style lab's real-layout stand-in (dev
-- tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/bagalignstep.lua [log] < /dev/null
-- The in-game check of a Mac player's four fixes (2026-12-11, Tools/tests/sleepbag.md
-- Q6-Q9), run through the kit with pretend time, Forever then retail: it
-- finishes, every verdict passes, nothing skipped. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local F = dofile("Tools/style-lab/frames.lua")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function All(log, pattern)
	local out = {}
	for _, line in ipairs(log or {}) do
		if line:find(pattern, 1, true) then out[#out + 1] = line end
	end
	return out
end

local function RunClient(client, want)
	print("== " .. client)
	local now, timers = 100, {}
	local errors
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow)
		F.SetUISize(2133, 1200)
		F.Install(wow)
		rawset(_G, "CreateFontFamily", false)
		wow.Methods.Click = function(self)
			local click = self:GetScript("OnClick")
			if click then click(self, "LeftButton") end
		end
		GetTime = function() return now end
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
		ERR_QUEST_OBJECTIVE_COMPLETE_S = "%s (Complete)"
		LE_GAME_ERR_QUEST_OBJECTIVE_COMPLETE_S = 294
		GetGameMessageInfo = function(kind) return kind == 294 and "ERR_QUEST_OBJECTIVE_COMPLETE_S" or nil end
		hooksecurefunc = function(target, name, post)
			if type(target) == "string" then target, name, post = _G, target, name end
			local old = target[name]
			rawset(target, name, function(...)
				local a, b, c, d = old(...)
				post(...)
				return a, b, c, d
			end)
		end
		errors = CreateFrame("Frame", "UIErrorsFrame", UIParent)
		rawset(errors, "AddMessage", function() end)
		rawset(errors, "Clear", function() end)
		rawset(errors, "TryDisplayMessage", function(self, kind, text, r, g, b)
			self:AddMessage(text, r, g, b, 1, kind)
			wow.Fire("UI_INFO_MESSAGE", kind, text)
		end)
	end)
	local line = ns.SleepBagState and ns.SleepBagState().frame
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.05
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			table.sort(due, function(a, b) return a.at < b.at end)
			for _, timer in ipairs(due) do
				local ok, err = pcall(timer.fn)
				if not ok and tostring(err):find("CardEventsTest") then print("ERR " .. tostring(err)) end
			end
			local update = line and line:IsShown() and line:GetScript("OnUpdate")
			if update then update(line, 0.05) end
			for _, slot in pairs(ns.Cards.Spots()) do
				local up = slot.frame and slot.frame:GetScript("OnUpdate")
				if up then pcall(up, slot.frame, 0.05) end
			end
		end
	end
	local shots, on = 0, false
	Screenshot = function() shots = shots + 1 end
	ns.PadTestBox = function() end
	ns.PadTestBoxHide = function() end
	ns.OnTaxi = function() return false end
	ns.PlayCardCueSound = function() end
	-- (The Letterbox is off to start since f6b8ddba, 2026-12-18; the cards' bar and this step's
	-- stand-in assume it is on, as for a player from before. The release run of v2.1.67 found it.)
	ns.db.letterbox = true
	ns.LetterboxUp = function() return on end
	ns.LetterboxHeight = function() return 60, 60 end
	ns.letterbox = { IsShown = function() return on end, top = { GetHeight = function() return 60 end } }
	ns.IsCineModeOn = function() return on end
	Cinematic_ToggleCineMode = function() on = not on ns.lastCinematic = on end
	if ns.MakeLazyPages then ns.MakeLazyPages("bagalignstep") end
	-- (No settings window here: an opened page's canvas and all over it shown,
	-- not placed. The tab's layout: the Menu Lab, card=sleepBag.)
	ns.noRealLayout = true
	local open = ns.OpenOptions
	ns.OpenOptions = function(page, ...)
		open(page, ...)
		local frame = ns.PageCanvas(page) and ns.PageCanvas(page).content
		while frame do
			frame:Show()
			frame = frame:GetParent()
		end
	end

	CinematicDB.cardEventsTestLog = nil
	ns.HandleSlash("debug cardevents bagalign")
	Advance(120)
	local log = CinematicDB.cardEventsTestLog
	local done = All(log, "DONE: ")[1]
	Check("finished, no FAIL", done and done:find(" 0 fail", 1, true) ~= nil, done)
	Check("every check ran", #All(log, "verdict PASS") == want, #All(log, "verdict PASS"))
	Check("no step skipped", #All(log, "SKIP") == 0)
	Check("CineMode put back off", not on)
	Check("the stand-in notch gone", ns.notchFake == nil)
	if fails > 0 or (arg and arg[1] == "log") then
		for _, each in ipairs(log or {}) do print("   | " .. each) end
	end
end

-- (2026-12-21: the Style tab's own checks went with the tabs: 12 and 6 became 8 and 5.)
RunClient("forever", 8)
RunClient("retail", 5)
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
