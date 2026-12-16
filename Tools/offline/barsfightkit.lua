-- The barsfight kit test on the stand-in (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/barsfightkit.lua [forever|retail] < /dev/null
-- Dev/BarsFightTest.lua: with SimpleSpellEfficiency "loaded", a pretend fight
-- and pretend blocked events, it runs to DONE with no Lua error, counts the
-- events by addon and action, and sees a bar left with no position.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local now, timers, tickers = 100, {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local fight = false
UnitAffectingCombat = function() return fight end
InCombatLockdown = function() return fight end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
Screenshot = function() end
ns.AddOnLoaded = function(name) return name == "SimpleSpellEfficiency" end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
-- Pretend bars; MainMenuBar loses its position in the fight.
local points = { MainMenuBar = 1 }
for _, name in ipairs({ "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "StanceBar" }) do
	local frame = CreateFrame("Frame", name, UIParent)
	_G[name] = frame
	frame.GetNumPoints = function() return points[name] or 1 end
	frame.GetPoint = function() if (points[name] or 1) == 0 then return nil end return "BOTTOM", UIParent, "BOTTOM", 0, 10 end
	frame.GetLeft = function() return 10 end
	frame.GetBottom = function() return 10 end
	frame.IsProtected = function() return true end
end
-- luacheck: pop
Check("a kit test", ns.TestKit.Has("barsfight") ~= nil)
ns.TestKitRun("barsfight full")
Advance(5)
fight = true
Advance(3)
points.MainMenuBar = 0
Advance(3)
fight = false
Advance(30)
local log, done, bad, lost, saw = CinematicDB.barsFightTestLog or {}, nil, nil, nil, nil
for _, line in ipairs(log) do
	done = done or (line:find("DONE: ", 1, true) and line)
	bad = bad or ((line:find("Lua error", 1, true) or line:find("attempt to", 1, true)) and line)
	lost = lost or line:find("FAIL fight: no bar was left with no position", 1, true) ~= nil
	saw = saw or line:find("BEFORE MainActionBar: shown", 1, true) ~= nil
	if not line:find("^%s*probe") then print("NOTE " .. line) end
end
Check("no Lua error", not bad, bad)
Check("whole bar lines before the pull", saw)
Check("a bar left with no position is seen", lost)
Check("ran to its DONE", done ~= nil, done)
print(fails == 0 and "all checks passed" or (fails .. " check(s) failed"))
os.exit(fails == 0 and 0 or 1)
