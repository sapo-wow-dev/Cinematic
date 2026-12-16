-- /cine debug btpsupport rehearsed (offline, Lua 5.1 via Tools/offline/run.py),
-- through the kit with pretend time:
--   python -I Tools/offline/run.py Tools/offline/blizzthreatplateskit.lua [log] < /dev/null
-- Dev/BlizzThreatPlatesSupportTest.lua on a stand-in of BlizzThreatPlates (two
-- friendly players' plates with target names, its own bar in its styles, a
-- threat number in the fight) and Effects' real ns.SetPlateAlpha, called with
-- what the test's rows ask for. Every step must pass, with its settings and
-- the player's rows put back; with the support taken out it must FAIL on the
-- hidden plates, the names alone and the styles. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local function RunCase(label, broken)
	print("== forever: " .. label)
	local now, fight, cine, timers, plates = 100, false, false, {}, {}
	local names, friends, style = true, false, 3
	local settings = { appearance = {} }
	local btp = {}
	for _, method in ipairs({ "ApplyNameplatePresentationScale", "ApplyNameplatePresentationAlpha",
		"ApplyThreatDisplayPriority", "SetQuestObjectiveIcon", "SetNameplateThreatAttachment" }) do
		btp[method] = function() end
	end
	function btp:GetTargetNamesEnabled() return names end
	function btp:GetFriendlyTargetNamesEnabled() return friends end
	function btp:SetTargetNamesEnabled(on) names = on end
	function btp:SetFriendlyTargetNamesEnabled(on) friends = on end
	function btp:GetNameplateStyle() return style end
	function btp:SetNameplateStyle(id)
		settings.appearance.customStyle = type(id) == "string" and id or nil
		if type(id) == "number" then style = id end
		for _, plate in ipairs(plates) do
			if type(id) == "string" then
				local anchor = CreateFrame("Frame", nil, plate)
				rawset(anchor, "part", true)
				plate.UnitFrame.btpATDOverlay = { anchor = anchor }
				btp:ApplyNameplatePresentationScale(anchor, plate.namePlateUnitToken)
			else
				plate.UnitFrame.btpATDOverlay = nil
			end
		end
	end
	local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(w)
		hooksecurefunc = function(target, name, post)
			if type(target) ~= "table" or not (target == btp or rawget(target, "part")) then return end
			local before = target[name]
			rawset(target, name, function(...) before(...) post(...) end)
		end
		w.Methods.GetAlpha = function(self) return rawget(self, "a") or 1 end
		w.Methods.SetAlpha = function(self, a) rawset(self, "a", a) end
		w.Methods.GetChildren = function(self) return unpack(self._children) end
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
		InCombatLockdown = function() return fight end
		UnitAffectingCombat = function() return fight end
		rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "BlizzThreatPlates-Forever" end)
		rawset(_G, "ForeverNameplates", btp)
		rawset(_G, "ForeverNameplatesSettings", settings)
		local welcome = CreateFrame("Frame", "BTPThreatWelcome", UIParent)
		welcome:Show()
	end)
	if broken then ns.addonPlateAlpha = nil end
	local db = ns.db
	UnitIsPlayer = function(unit) return type(unit) == "string" and unit:find("^nameplate[12]$") ~= nil end
	UnitIsFriend = function(_, unit) return unit == "nameplate1" or unit == "nameplate2" end
	-- (q0b35, the game: UnitExists(<plate unit>.."target") said no with target names up: the test must not wait on it.)
	UnitExists = function() return false end
	C_NamePlate = C_NamePlate or {}
	C_NamePlate.GetNamePlates = function() return plates end
	C_NamePlate.GetNamePlateForUnit = function() return nil end
	GetRaidTargetIndex = function() return nil end
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function()
		cine = not cine
		ns.lastCinematic = cine
	end
	ns.lastCinematic = false
	-- (The kit's plate setup writes game settings: its own checks are its own test's.)
	local kit = ns.TestKit
	ns.plates.testCrowd = nil
	for i = 1, 2 do
		local plate = CreateFrame("Frame", nil, UIParent)
		local frame = CreateFrame("Frame", nil, plate)
		frame.unit = "nameplate" .. i
		frame.healthBar = { GetRegions = function() end, cinematicLoneRegions = {} }
		frame.RaidTargetFrame = false
		plate.UnitFrame, plate.namePlateUnitToken = frame, frame.unit
		local front = CreateFrame("Frame", nil, plate)
		rawset(front, "part", true)
		plate.btpTargetNameFront = front
		btp:ApplyNameplatePresentationScale(front, frame.unit)
		plates[i] = plate
	end
	-- (q9138: the crowd set's enemy and NPC plates stay asleep when friendly players' wake.)
	do
		local plate = CreateFrame("Frame", nil, UIParent)
		local frame = CreateFrame("Frame", nil, plate)
		frame.unit = "nameplate3"
		frame.healthBar = { GetRegions = function() end, cinematicLoneRegions = {} }
		frame.RaidTargetFrame = false
		plate.UnitFrame, plate.namePlateUnitToken = frame, frame.unit
		plates[3] = plate
	end
	local function Fade()
		for i, plate in ipairs(plates) do
			local alpha, body = 1, 1
			if i == 3 then
				alpha, body = 0, 0
			elseif cine and not fight then
				body = db.plateAlwaysFriends and 1 or 0
				alpha = (db.plateAlwaysFriends or db.nameAlwaysFriends) and 1 or 0
			end
			-- (As the game's fade does: Effects.lua asks the sleep what shows.)
			ns.plateSleep.Decide(plate, alpha, 0, 0)
			ns.SetPlateAlpha(plate, alpha, alpha * body)
			ns.plateSleep.After(plate)
		end
	end
	Screenshot = function() end
	ns.PadTestBoxHide = function() end
	ns.PadTestBox = function(words)
		words = tostring(words)
		if words:find("Where are you now", 1, true) then
			C_Timer.After(1, function()
				local running = kit.Running()
				if running and running.waiting then running.waiting.answer("button", "In a city") end
			end)
		elseif words:find("Hit any easy mob", 1, true) then
			C_Timer.After(1, function()
				fight = true
				local threat = CreateFrame("Frame", nil, plates[1])
				rawset(threat, "part", true)
				threat.btpThreatPriorityApplied = true
				btp:ApplyThreatDisplayPriority(threat)
				local running = kit.Running()
				if running and running.waiting then running.waiting.answer("PLAYER_REGEN_DISABLED") end
			end)
		elseif words:find("Finish the fight", 1, true) then
			C_Timer.After(1, function() fight = false end)
		end
	end
	db.plateAlwaysFriends, db.nameAlwaysFriends = false, true
	-- (The solo and addon list steps are Reload clicks: the addon kit's own test covers them.)
	ns.HandleSlash("debug btpsupport full place fightfirst off hidden name bar sleep styles back fight")
	local log
	for _ = 1, 400 / 0.05 do
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, timer in ipairs(due) do pcall(timer.fn) end
		Fade()
		log = CinematicDB.btpSupportTestLog
		if log and tostring(log[#log]):find("DONE", 1, true) then break end
	end
	local done, bad, passed = nil, {}, 0
	for _, line in ipairs(log or {}) do
		if line:find("DONE: ", 1, true) then done = line end
		if line:find("verdict FAIL", 1, true) then bad[#bad + 1] = line end
		if line:find("verdict PASS", 1, true) then passed = passed + 1 end
	end
	if broken then
		Check("without the support it FAILs", #bad >= 5, #bad)
	else
		Check("finished, no FAIL", done ~= nil and #bad == 0 and passed >= 16, tostring(done) .. ", " .. passed .. " passed")
	end
	if arg and arg[1] == "log" or (not broken and (not done or #bad > 0)) then
		for _, line in ipairs(log or {}) do print("   | " .. line) end
	end
	Check("its target names and style are back", names and not friends and style == 3
		and settings.appearance.customStyle == nil, settings.appearance.customStyle)
	Check("the player's rows are back", db.plateAlwaysFriends == false and db.nameAlwaysFriends == true)
end

RunCase("as built")
RunCase("the support taken out", true)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
