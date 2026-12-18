-- The flight trace test (Dev/FlightTraceTest.lua) on a pretend flight, through the real
-- test kit with pretend time:
--   python -I Tools/offline/run.py Tools/offline/flighttrace.lua < /dev/null
-- A straight 40 s flight at 20 yd/s, and one that bends (an L), plus a flight whose
-- position reads are secret (the verdict FAILs, the run goes on). Checks the numbers the
-- trace says: reads, path against the straight line, cruise speed, the wait at the ends.
-- luacheck: push ignore 111 112 113 121 122 212 431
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
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })

local function RunClient(client)
	print("== " .. client)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		issecretvalue = function(value) return value == SECRET end
	end)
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
			now = now + 0.05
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
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	local cine = true
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	ns.PadTestBox = function() end
	ns.PadTestBoxHide = function() end
	local Slash = ns.HandleSlash
	ns.HandleSlash = function(text)
		local was = cine
		Slash(text)
		if was and not cine then Advance(1.6) end
	end

	-- The pretend flight: takes off at T0, 40 s long, 20 yd/s after a 1 s start; bend = turns at half.
	local T0, LEN, bend, secret
	local function Where(t)
		local d = t <= 1 and 10 * t * t or 10 + 20 * (t - 1) -- (yards along the path)
		if t >= LEN then d = 10 + 20 * (LEN - 1) end
		if bend and d > 400 then return 5000 + (d - 400), 600 end -- (an L: west first, then north)
		return 5000, 1000 - d
	end
	UnitOnTaxi = function() return T0 ~= nil and now >= T0 and now < T0 + LEN end
	UnitPosition = function()
		if secret then return SECRET, SECRET, SECRET end
		local n, w = Where(now - T0)
		return n, w, 20
	end
	GetUnitSpeed = function() return 20 end
	IsPlayerSpell = function() return false end

	for _, case in ipairs({ { name = "straight", bend = false }, { name = "bent", bend = true },
		{ name = "secret", bend = false, secret = true } }) do
		bend, secret, LEN = case.bend, case.secret, 40
		ns.flight = { route = "A, X > B, Y", start = now + 5 }
		ns.db.flightTimes = { ["A, X > B, Y"] = 118.5 }
		T0 = now + 5
		ns.HandleSlash("debug flighttrace")
		Advance(60)
		local log = CinematicDB.flightTraceTestLog
		local done = Has(log, "DONE: ")
		print("-- " .. case.name .. ": " .. tostring(done))
		Check(case.name .. ": finished", done ~= nil)
		local flight = Has(log, "flight A, X > B, Y: ")
		Check(case.name .. ": reads about 4 a second over about 40 s", flight and tonumber(flight:match(": (%d+) reads")) >= 120, flight)
		local pathLine = Has(log, "path %d+ yd")
		local speedLine = Has(log, "speed: cruise")
		if case.secret then
			Check("secret: the verdict FAILs, no Lua error", Has(log, "verdict FAIL") ~= nil and Has(log, "[Ee]rror:") == nil, Has(log, "verdict FAIL"))
		else
			Check(case.name .. ": no FAIL", Has(log, "verdict FAIL") == nil, Has(log, "verdict FAIL"))
			Check(case.name .. ": cruise 20", speedLine and speedLine:find("cruise %(median of one second moves%) 20.0 yd/s") ~= nil, speedLine)
			Check(case.name .. ": saved time named", Has(log, "route A, X > B, Y, our saved time 118.5") ~= nil)
			local ratio = pathLine and tonumber(pathLine:match("path/straight ([%d.]+)"))
			if case.bend then
				Check("bent: path longer than the straight line", ratio and ratio > 1.2, pathLine)
			else
				Check("straight: path = the straight line", ratio and ratio < 1.02, pathLine)
			end
		end
		Advance(5)
	end
end

RunClient("forever")
RunClient("retail")
print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
