-- The calibration test, end to end (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/simcalibrate.lua
-- Dev/SimCalibrateTest.lua (/cine debug simcalibrate) on the stand-in game
-- (Forever) with a small pretend world (plates coming and going, a fight
-- with secret health): both steps run, each minute is saved with its lines,
-- frames and the profiler's counts; then Tools/sim/convert.py --calibration
-- turns them into scenarios and Tools/sim/calibrate.lua replays them on the
-- bench against those counts. The pretend world proves the tools' logic, not
-- one game fact (the stand-in's profiler and the bench see the same code, so
-- their counts agreeing here says nothing about the game).
-- luacheck: push ignore 111 112 113 121 122 142 143 212 431
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(lines, pattern)
	for _, line in ipairs(lines or {}) do
		if line:find(pattern) then return line end
	end
end

local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(w)
	issecretvalue = function(value) return value == SECRET end
	-- (A frame the stand-in doesn't have is its stub, whose parent is the stub
	-- again: a walk up the parents, as UI/Chat.lua's MarkChatHolders does,
	-- never ended. In the game it ends; the bench patches it the same way.)
	rawset(w.Stub, "GetParent", function() return nil end)
	w.Methods.RegisterAllEvents = function(self)
		self._events = setmetatable({}, { __index = function() return true end })
	end
end)
local now = 100
local timers = {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	timers[#timers + 1] = t
	return t
end
local fight, plates = false, 0
InCombatLockdown = function() return fight end
UnitAffectingCombat = function() return fight end
UnitExists = function(unit)
	if unit == "player" then return true end
	if unit == "target" then return fight end
	local n = tonumber((unit or ""):match("^nameplate(%d+)$") or "")
	return n ~= nil and n <= plates
end
UnitHealth = function(unit) return (fight and unit ~= "player") and SECRET or 100 end
UnitGUID = function(unit) return unit == "player" and "Player-1-00000001" or ("Creature-0-1-0-1-" .. #unit .. "-1") end
UnitName = function(unit) return unit == "player" and "Tester" or "Mob" end
C_AddOns = { GetNumAddOns = function() return 1 end, GetAddOnInfo = function() return "CinematicDev" end,
	IsAddOnLoaded = function() return true, true end }

local box = ""
ns.PadTestBox = function(text, sub) box = tostring(text) .. " | " .. tostring(sub) end
ns.PadTestBoxHide = function() end
local t = 0
local function World(dt)
	t = t + dt
	if math.floor(t * 2) ~= math.floor((t - dt) * 2) then -- (twice a second: a plate comes or goes)
		if plates < 5 then
			plates = plates + 1
			wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. plates)
		else
			wow.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate" .. plates)
			plates = plates - 1
		end
	end
	if fight and math.random() < 4 * dt then wow.Fire("UNIT_HEALTH", "target") end
end
local function Frames(dt)
	-- (Only the frames there when the pass starts: an OnUpdate that makes a
	-- frame each time would grow the list under ipairs and the pass never ends.)
	local count = #wow.frames
	for k = 1, count do
		local frame = wow.frames[k]
		local fn = frame._scripts and frame._scripts.OnUpdate
		local shown, f = true, frame
		while type(f) == "table" do
			if rawget(f, "_shown") == false then shown = false break end
			f = rawget(f, "_parent")
		end
		if fn and shown then pcall(fn, frame, dt) end
	end
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.05
		World(0.05)
		local due = {}
		for k = #timers, 1, -1 do
			local tm = timers[k]
			if not tm.cancelled and (tm.at or tm.next) <= now then due[#due + 1] = tm end
		end
		for k = #due, 1, -1 do
			local tm = due[k]
			if tm.every then
				tm.next = now + tm.every
				tm.fn(tm)
			else
				for j = #timers, 1, -1 do if timers[j] == tm then table.remove(timers, j) end end
				tm.fn()
			end
		end
		Frames(0.05)
	end
end
math.randomseed(3)
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
ns.simCalibrateSeconds = 5 -- (short minutes: the logic is the same, the run stays under a minute)
ns.HandleSlash("debug simcalibrate")
local asked = {}
for _ = 1, 3000 do
	Advance(0.5)
	local run = ns.TestKit.Running()
	if not run then break end
	-- (You start by mobs: "By mobs" first, then the city's Ready.)
	local buttons = run.buttons or {}
	if not asked[box] and buttons["By mobs"] then
		asked[box] = true
		fight = true
		wow.Fire("PLAYER_REGEN_DISABLED")
		Click(buttons["By mobs"])
	elseif not asked[box] and box:find("Ready", 1, true) and buttons.Ready then
		asked[box] = true
		fight = false
		wow.Fire("PLAYER_REGEN_ENABLED")
		Click(buttons.Ready)
	end
end
fight = false
Check("the order follows where you are: the fight minute first, then the city's",
	Has(CinematicDB.simCalibrateTestLog, "simcal quest|") and Has(CinematicDB.simCalibrateTestLog, "simcal city|")
	and (function()
		local q, c
		for i, line in ipairs(CinematicDB.simCalibrateTestLog) do
			if line:find("simcal quest|", 1, true) then q = i end
			if line:find("simcal city|", 1, true) then c = i end
		end
		return q and c and q < c
	end)())
local log = CinematicDB.simCalibrateTestLog
Check("finished DONE", Has(log, "DONE: ") ~= nil, Has(log, "DONE: ") or tostring(ns.TestKit.Running()))
local cal = CinematicDB.simCalibration or {}
for _, key in ipairs({ "city", "quest" }) do
	local rec = cal[key]
	Check(key .. ": lines and frames recorded", rec and #rec.lines > 10 and #rec.frames > 50,
		rec and (#rec.lines .. " lines, " .. #rec.frames .. " frames"))
	local calls = rec and rec.header.gameCalls
	local n = 0
	for _ in pairs(calls or {}) do n = n + 1 end
	Check(key .. ": the profiler's counts in the header", n > 3 and tonumber(rec.header.fps) ~= nil, n)
	Check(key .. ": its own settings writes left out", rec and Has(rec.lines, "\te\tCVAR_UPDATE\t") == nil)
	Check(key .. ": a log line", Has(log, "simcal " .. key .. "|") ~= nil, Has(log, "simcal " .. key .. "|"))
end
Check("the fight minute has the secret health", cal.quest and Has(cal.quest.lines, "\ts\ttarget\thp\t%?$") ~= nil)
Check("no FAIL lines", not Has(log, "verdict FAIL"), Has(log, "verdict FAIL"))

-- Saved as the game would, converted, compared on the bench.
local function Serialize(v, indent)
	indent = indent or ""
	if type(v) == "table" then
		local out, keys = { "{\n" }, {}
		for k in pairs(v) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for _, k in ipairs(keys) do
			local key = type(k) == "number" and ("[" .. k .. "]") or ("[%q]"):format(k)
			if type(v[k]) == "table" or type(v[k]) == "string" or type(v[k]) == "number" or type(v[k]) == "boolean" then
				out[#out + 1] = indent .. "\t" .. key .. " = " .. Serialize(v[k], indent .. "\t") .. ",\n"
			end
		end
		out[#out + 1] = indent .. "}"
		return table.concat(out)
	elseif type(v) == "string" then
		return ("%q"):format(v)
	end
	return tostring(v)
end
local tmp = os.getenv("TEMP") or os.getenv("TMP") or "."
local sv = tmp .. "/CinematicDev-calibration-offline.lua"
local outDir = tmp .. "/simcalibrate-offline"
local f = assert(io.open(sv, "w"))
f:write("CinematicDB = " .. Serialize({ simCalibration = cal, liveProfile = CinematicDB.liveProfile }) .. "\n")
f:close()
local said = io.popen(('python -I Tools/sim/convert.py --calibration --file "%s" --out "%s" 2>&1'):format(sv, outDir)):read("*a")
Check("converted: calibrate-city and calibrate-quest", said:find("calibrate-city", 1, true) ~= nil
	and said:find("calibrate-quest", 1, true) ~= nil, said)
local scenario = io.open(outDir .. "/calibrate-city-forever.lua", "r") and dofile(outDir .. "/calibrate-city-forever.lua")
Check("the scenario carries the game's counts", scenario and type(scenario.header.gameCalls) == "table"
	and scenario.header.calibration == "game")
os.remove(sv)
-- (calibrate.lua reads Tools/sim/scenarios: pointed at the temp folder by copying the one file in.)
local copy = "Tools/sim/scenarios/calibrate-offline-forever.lua"
local src = io.open(outDir .. "/calibrate-city-forever.lua", "r")
if src then
	local text = src:read("*a")
	src:close()
	local dst = assert(io.open(copy, "w"))
	dst:write(text)
	dst:close()
end
local compared = io.popen('python -I Tools/offline/run.py Tools/sim/calibrate.lua calibrate-offline-forever 2>&1'):read("*a")
Check("calibrate.lua compares it: names ok/off, CineMode, errors", compared:find("names: %d+ ok") ~= nil
	and compared:find("CineMode: game", 1, true) ~= nil, compared)
os.remove(copy)
os.remove("Tools/sim/calibration/calibrate-offline-forever.txt")
os.remove(outDir .. "/calibrate-city-forever.lua")
os.remove(outDir .. "/calibrate-quest-forever.lua")

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
