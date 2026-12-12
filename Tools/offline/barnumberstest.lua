-- /cine debug barnumbers (Dev/BarNumbersTest.lua) through the kit on the
-- stand-in game, pretend time: the number up on hover passes, and one that
-- never comes up on hover (broken) fails, so the test can't pass by accident.
--   python -I Tools/offline/run.py Tools/offline/barnumberstest.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local now, timers, tickers = 100, {}, {}
local hovered, broken = false, false
local cvars = { statusText = "1", statusTextDisplay = "NONE" }
local bar, text
-- (loses: the bug, the number lost as a portrait shape comes off; its count reads secret then.)
local LOST, lost, loses, shaped = {}, false, false, false
issecretvalue = function(value) return rawequal(value, LOST) end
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
	bar.TextString, bar.LeftText, bar.RightText, frame.manabar = text, false, false, false
	text.GetNumPoints = function() return lost and LOST or 1 end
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
ns.RefreshUnitStyle = function()
	if loses and shaped and ns.db.ufShape == "game" then lost = true end
	shaped = ns.db.ufShape == "circle"
end
ns.ApplyUnitFrameParts = function() end
ns.MouseFocus = function() return nil end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
ns.TestKit.GamepadUI = function() return false end

local function Run(label, isBroken, want, steps)
	broken, hovered = isBroken, false
	CinematicDB.barNumbersTestLog = nil
	local before = { style = ns.db.ufStyle, color = ns.db.ufHealthColor, shape = ns.db.ufShape, part = ns.db.unitPartPlayerNumbers }
	local started = now
	ns.HandleSlash("debug barnumbers" .. (steps or " 1 2 3 4"))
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
Run("a player's settings and a shape on and off", false, "1 pass, 0 fail, 0 skip", " 5 6")
Run("the shape taken off part by part", false, "0 pass, 0 fail, 0 skip", " 7")
Run("the numbers kept", false, "7 pass, 0 fail, 0 skip", " 8")
loses = true
Run("the numbers lost as the shape comes off", false, "1 pass, 6 fail, 0 skip", " 8")
loses = false
-- (Step 9: rows from 20 down to 0 with the strip of 18 over them, middle 19; the bar drawn.)
local middle, rowUp, frame = 19, true, _G.PlayerFrame
frame.portrait = { GetCenter = function() return 0, middle end }
frame.IsVisible = function() return true end
bar.GetHeight = function() return 20 end
_G.TargetFrame = frame
UnitExists = function() return hovered end
local drawn = { IsVisible = function() return true end }
_G.PersonalResourceDisplayFrame = CreateFrame("Frame", nil, UIParent)
_G.PersonalResourceDisplayFrame.PowerBar = drawn
ns.PersonalPowerPlace = function() return rowUp, 1, 2, 3, 4 end
ns.why.RowEntries = function() return {}, { prdpower = { onScreen = rowUp } } end
Run("rows level, the Why row on screen", false, "3 pass, 0 fail, 0 skip", " 9")
middle, rowUp = 35, false
Run("rows 16 low, the Why row off screen", false, "0 pass, 3 fail, 0 skip", " 9")
-- luacheck: pop
