-- /cine debug barnumbers (Dev/BarNumbersTest.lua) through the kit on the
-- stand-in game, pretend time: the number up on hover passes, and one that
-- never comes up on hover (broken) fails, so the test can't pass by accident.
--   python -I Tools/offline/run.py Tools/offline/barnumberstest.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local now, timers, tickers = 100, {}, {}
local hovered, broken = false, false
local cvars = { statusText = "1", statusTextDisplay = "NONE" }
local bar, text
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	GetMouseFoci = function() return {} end
	local frame = CreateFrame("Frame", "PlayerFrame", UIParent)
	bar = CreateFrame("StatusBar", nil, frame)
	frame.healthbar = bar
	frame.GetEffectiveAlpha = function() return 1 end
	bar.GetEffectiveAlpha = frame.GetEffectiveAlpha
	bar.IsVisible = function() return true end
	bar.IsMouseOver = function() return hovered end
	bar.GetLeft, bar.GetRight = function() return 0 end, function() return 100 end
	bar.GetBottom, bar.GetTop = function() return 0 end, function() return 20 end
	text = bar:CreateFontString()
	text.GetParent = function() return bar end
	text.IsVisible = function() return cvars.statusText == "1" or (hovered and not broken) end
	text.GetAlpha = function() return 1 end
	text.GetCenter = function() return 50, 10 end
	text.GetText = function() return "10 / 10" end
	bar.TextString = text
end)
local getCVar = GetCVar
GetCVar = function(name) if cvars[name] then return cvars[name] end return getCVar(name) end
SetCVar = function(name, value) cvars[name] = value end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.RefreshUnitStyle, ns.ApplyUnitFrameParts = function() end, function() end
ns.MouseFocus = function() return nil end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
ns.TestKit.GamepadUI = function() return false end

local function Run(label, isBroken, want)
	broken, hovered = isBroken, false
	CinematicDB.barNumbersTestLog = nil
	local before = { style = ns.db.ufStyle, color = ns.db.ufHealthColor, shape = ns.db.ufShape, part = ns.db.unitPartPlayerNumbers }
	local started = now
	ns.HandleSlash("debug barnumbers full")
	for _ = 1, 600 do
		now = now + 0.1
		if now > started + 15 then hovered = true end
		for i = #timers, 1, -1 do
			if timers[i] and timers[i].at <= now then table.remove(timers, i).fn() end
		end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
	end
	local done
	for _, line in ipairs(CinematicDB.barNumbersTestLog or {}) do
		print("  " .. tostring(line))
		if line:find("DONE: ", 1, true) then done = line end
	end
	print((done and done:find(want, 1, true) and "PASS" or "FAIL") .. " " .. label .. ": " .. tostring(done))
	local back = cvars.statusText == "1" and cine == false and ns.db.ufStyle == before.style
		and ns.db.ufHealthColor == before.color and ns.db.ufShape == before.shape and ns.db.unitPartPlayerNumbers == before.part
	print((back and "PASS" or "FAIL") .. " " .. label .. ": Status Text, CineMode and settings back")
end
Run("number up on hover", false, "6 pass, 0 fail")
Run("number never up on hover", true, "1 pass, 5 fail")
-- luacheck: pop
