-- /cine debug loadingcam (Dev/LoadingCamTest.lua, B88) through the test kit on
-- the stand-in: step 1 reads the camera speed settings, step 2 starts its
-- turning script (no loading screen here: it waits on the user), a stop ends
-- it. Preflight only: the loading screen itself is the in-game run.
--
--   python -I Tools/offline/run.py Tools/offline/loadingcamtest.lua < /dev/null
-- Exit 1 on any problem.
-- luacheck: ignore 111 112 113 121 122 212 431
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

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
local now, timers, tickers = 100, {}, {}
GetTime = function() return now end
C_Timer.After = function(secs, fn) timers[#timers + 1] = { at = now + secs, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, fn = fn, next = now + every, Cancel = function(self) self.cancelled = true end }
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
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
Screenshot = function() end
UnitAffectingCombat = function() return false end -- (the stand-in answers with a table: a fight)

ns.HandleSlash("debug loadingcam 1 2")
Advance(8)
local log = CinematicDB.loadingCamTestLog
if os.getenv("KIT_DEBUG") then for _, line in ipairs(log or {}) do print("  | " .. line) end end
Check("base: the speed settings were read", Has(log, "base: cameraYawMoveSpeed") ~= nil)
Check("base: the script calls exist", Has(log, "verdict PASS.-script calls") ~= nil, Has(log, "FAIL"))
Check("cross: the script started", Has(log, "verdict PASS.-the script started") ~= nil, Has(log, "FAIL"))
Check("cross: it is playing", ns.PlayingCameraScript() ~= nil)
Check("cross: 2 s in, its speeds were logged", Has(log, "2 s into the script") ~= nil)
Check("cross: waiting on the user, no verdict yet", Has(log, "a loading screen came up") == nil)
ns.HandleSlash("debug loadingcam") -- (stops)
Advance(3)
ns.StopCameraScript()
Check("stopped: no script playing", ns.PlayingCameraScript() == nil)
os.exit(fails == 0 and 0 or 1)
