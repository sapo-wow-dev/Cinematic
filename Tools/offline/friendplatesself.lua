-- /cine debug friendplates self (Dev/FriendPlatesTest.lua) through the kit on the stand-in: passes with no plate of
-- yours, fails with one, can't pass with friendly plates off, and puts your settings back.
--   python -I Tools/offline/run.py Tools/offline/friendplatesself.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local now, timers, tickers = 100, {}, {}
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
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end end
	end
end
local cine = true
ns.lastCinematic = true
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
Screenshot = function() end
local mine, cvars, stuck = nil, {}, false
GetCVar = function(name) return cvars[name] or "0" end
SetCVar = function(name, value) if not stuck then cvars[name] = tostring(value) end end
C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
UnitExists, UnitIsUnit = function() return true end, function() return true end
UnitIsPlayer, UnitIsFriend, UnitIsPVP = function() return true end, function() return true end, function() return false end
UnitSelectionColor = function() return 0, 1, 0 end
C_NamePlate.GetNamePlateForUnit = function() return mine end
C_NamePlate.GetNamePlates = function() return {} end
local number
for _, def in pairs(ns.TestKit.tests or {}) do
	if def.name == "friendplates" then for i, step in ipairs(def.steps) do if step.key == "self" then number = i end end end
end
ns.db.plateAlwaysYourTarget = false
local function Run()
	CinematicDB.friendPlatesLog = nil
	ns.HandleSlash("debug friendplates " .. (number or "self"))
	Advance(60)
	local log = CinematicDB.friendPlatesLog or {}
	for _, line in ipairs(log) do if line:find("DONE", 1, true) then return line, log end end
	return "", log
end
local done, log = Run()
Check("no plate of yours: passes, both CineMode states", done:find("2 pass", 1, true) and done:find(" 0 fail", 1, true), done)
if fails > 0 then for _, line in ipairs(log) do print("  " .. line) end end
Check("your setting back", ns.db.plateAlwaysYourTarget == false)
Check("CineMode on again", cine)
mine = CreateFrame("Frame")
done = Run()
Check("a plate of yours: fails", done:find("fail", 1, true) and not done:find(" 0 fail", 1, true), done)
mine, stuck, cvars = nil, true, {}
done = Run()
Check("friendly plates off: can't pass", done:find("0 pass", 1, true), done)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
