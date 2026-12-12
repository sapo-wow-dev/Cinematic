-- /cine debug threatpercent (Dev/ThreatPercentTest.lua) through the kit on the
-- stand-in game, pretend time, the addon's own row code running: it passes
-- with the game drawing the number as it does, skips what a fight too short
-- leaves out, and fails when the setting does nothing or a fight refuses it,
-- so it can't pass by accident. Your setting and rows are back after each.
--   python -I Tools/offline/run.py Tools/offline/threatpercentkit.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local now, timers, tickers = 100, {}, {}
local cvars = { threatshownumeric = "0" }
local fight, target, dead, deaf, refuses, alone = false, false, false, false, false, false
local function Region(parent, shown)
	local region, alpha = CreateFrame("Frame", nil, parent), 1
	region.SetAlpha = function(_, a) alpha = a end
	region.GetAlpha = function() return alpha end
	region.IsShown = shown
	region.GetScaledRect = function() return 400, 500, 49, 18 end
	return region
end
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
	UnitExists = function(unit) return unit == "target" and target end
	UnitDetailedThreatSituation = function() return true, 3, 100, 100 end
	UnitThreatPercentageOfLead = function() return alone and 0 or 49 end
	UnitClassification = function() return "normal" end
	UnitIsDead = function() return dead end
	local frame = CreateFrame("Frame", "TargetFrame", UIParent)
	local function Threat() return fight and target and not dead end
	frame.threatIndicator = Region(frame, Threat)
	frame.threatNumericIndicator = Region(frame, function() return Threat() and not deaf and not alone and cvars.threatshownumeric == "1" end)
	frame.threatNumericIndicator.text = { GetText = function() return "49%" end }
	frame.TargetFrameContent = { TargetFrameContentMain = { Name = Region(frame) } }
	GetCVar = function(name) return cvars[tostring(name):lower()] or "0" end
	SetCVar = function(name, value)
		if refuses and fight then return end
		cvars[tostring(name):lower()] = tostring(value)
	end
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
end)
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
ns.db.enabled, ns.db.handleFrames = true, true
ns.IsCineModeOn = function() return false end
ns.RefreshUnitStyle = function() end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
ns.TestKit.GamepadUI = function() return false end
-- (A part by more than Always fades in the frames' own loop.)
local FRAMES
for i = 1, 30 do
	local name, value = debug.getupvalue(ns.HoldUnitParts, i)
	if name == "FRAMES" then FRAMES = value end
end

local fails = 0
local function Run(label, opts, want)
	deaf, refuses, dead, alone = opts.deaf, opts.refuses, false, opts.alone
	fight, target = false, false
	CinematicDB.threatPercentTestLog = nil
	cvars.threatshownumeric = opts.yours or "0"
	local started = now
	ns.HandleSlash("debug threatpercent " .. opts.steps)
	for _ = 1, 900 do
		now = now + 0.1
		local t = now - started
		fight = t > 20 and t < 20 + (opts.length or 25)
		target = t > 20
		dead = t > 20 + (opts.length or 25)
		ns.ApplyUnitFrameParts()
		FRAMES.StepFades(0.1)
		for i = #timers, 1, -1 do
			if timers[i] and timers[i].at <= now then table.remove(timers, i).fn() end
		end
		for _, tick in ipairs(tickers) do
			if not tick.cancelled and tick.next <= now then tick.next = now + tick.every tick.fn(tick) end
		end
	end
	local done
	for _, line in ipairs(CinematicDB.threatPercentTestLog or {}) do
		if line:find("DONE: ", 1, true) then done = line end
	end
	local ok = done and done:find(want, 1, true) and cvars.threatshownumeric == (opts.yours or "0")
		and ns.db.unitPartTargetThreatPercent == false and not ns.db.combatShow.unitPartTargetThreatPercent
	if not ok then
		fails = fails + 1
		for _, line in ipairs(CinematicDB.threatPercentTestLog or {}) do print("  " .. tostring(line)) end
	end
	print((ok and "PASS " or "FAIL ") .. label .. ": " .. tostring(done) .. ", yours after " .. cvars.threatshownumeric)
end
Run("the setting on and back", { steps = "1" }, "6 pass, 0 fail")
Run("the same, yours on already", { steps = "1", yours = "1" }, "6 pass, 0 fail")
Run("a fight", { steps = "3" }, "7 pass, 0 fail, 0 skip")
Run("a fight, nobody else on the mob: no number, as the game does", { steps = "3", alone = true }, "7 pass, 0 fail, 0 skip")
Run("a fight too short", { steps = "3", length = 2 }, "2 pass, 0 fail, 3 skip")
Run("a game that never draws it", { steps = "3", deaf = true }, "5 pass, 2 fail")
Run("a fight that refuses the setting", { steps = "3", refuses = true }, "5 pass, 2 fail")
Run("the looks", { steps = "4" }, "0 pass, 0 fail")
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
if fails > 0 then os.exit(1) end
