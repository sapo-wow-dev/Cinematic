-- /cine debug stylestudio colorstable (Dev/StyleStudioTest.lua) run on the stand-in
-- with pretend time, before it goes in game (offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/stylestudiocolorskit.lua [forever|retail] < /dev/null
-- It must reach DONE with no Lua error and put the Style pages and the
-- theme back. Its verdicts on the stand-in are printed (KIT_LOG=1 for all).
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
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

local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
-- (The stand-in's Click does nothing: run OnClick, so the welcome row's switch flips.)
wow.Methods.Click = function(self, button)
	local fn = self:GetScript("OnClick")
	if fn then fn(self, button or "LeftButton") end
end
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
pcall(ns.SetProfile, "Cinema")
local now = 100
local timers, tickers = {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for i = #tickers, 1, -1 do
			local t = tickers[i]
			if t.cancelled then
				table.remove(tickers, i)
			elseif t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
InCombatLockdown = function() return false end
Screenshot = function() end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end

Check("a kit test", ns.TestKit.Has("stylestudio") ~= nil)
-- (The stand-in's game has the two settings, as Forever's: so the ticks draw.)
local cvars = { nameplateShowFriendlyClassColor = "1", nameplateShowClassColor = "0" }
GetCVar = function(name) return cvars[name] end
SetCVar = function(name, value) cvars[name] = tostring(value) end
local before = cvars.nameplateShowFriendlyClassColor
-- (A popup stood in: shown with its data, as the game's StaticPopup keeps them.)
StaticPopupDialogs = StaticPopupDialogs or {}
local popup
StaticPopup_Show = function(which, _, _, data)
	popup = popup or CreateFrame("Frame", "StaticPopup1")
	popup.which, popup.data, popup.up = which, data, true
	local hide = popup.Hide
	popup.Hide = function(self) self.up = false hide(self) end
	return popup
end
StaticPopup_Visible = function(which) if popup and popup.up and popup.which == which then return "StaticPopup1" end end
ns.TestKitRun("stylestudio colorstable")
Advance(120)
local log = CinematicDB.styleStudioTestLog
local lua = Has(log, "Lua error")
Check("no Lua error", lua == nil, lua)
local done = Has(log, "DONE: ")
Check("DONE", done ~= nil and not ns.TestKit.Running(), done or (log and log[#log]))
local failed = Has(log, "verdict FAIL")
Check("no FAIL verdict on the stand-in", failed == nil, failed)
Check("the game's setting put back", cvars.nameplateShowFriendlyClassColor == before, cvars.nameplateShowFriendlyClassColor)
for _, line in ipairs(log or {}) do
	if os.getenv("KIT_LOG") or line:find("FAIL") or line:find("verdict") then print("  log: " .. line) end
end
print(fails == 0 and "ALL PASS" or ("FAILED " .. fails))
-- luacheck: pop
if fails > 0 then os.exit(1) end
