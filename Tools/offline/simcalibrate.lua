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
local secretWork = false -- (true: debugstack() comes back secret, as in the game's secret work)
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
	-- The game's frames and calls (the frame map): a player frame with a
	-- health bar and a target frame, their paths as the game's GetDebugName
	-- gives them, hooks for real (a post hook, as the game's), a global the
	-- game calls, and the game's stack text naming the addon's own files as
	-- the game does (Interface/AddOns/CinematicDev/...): Core.OwnCall tells
	-- Cinematic's calls from the game's by it.
	w.Methods.GetDebugName = function(self)
		local parent = rawget(self, "_parent")
		if rawget(self, "_name") then return self._name end
		if parent and rawget(self, "_key") then return w.Methods.GetDebugName(parent) .. "." .. self._key end
		return "anon"
	end
	w.Methods.IsEventRegistered = function(self, event) return self._events[event] ~= nil end
	w.Methods.SetAlpha = function(self, alpha) self._alpha = alpha end
	w.Methods.GetStatusBarColor = function() return 0, 0.8, 0, 1 end
	w.Methods.GetAlpha = function(self) return self._alpha or 1 end
	local hookLines = {}
	hooksecurefunc = function(a, b, c)
		local target, name, post
		if type(a) == "string" then target, name, post = _G, a, b else target, name, post = a, b, c end
		if target == w.Stub or type(post) ~= "function" then return end
		local old = target[name]
		local wrapper = function(...)
			local results = { old(...) }
			post(...)
			return unpack(results, 1, table.maxn(results))
		end
		local info = debug.getinfo(wrapper, "S")
		hookLines.from, hookLines.to = info.linedefined, info.lastlinedefined
		rawset(target, name, wrapper)
	end
	debugstack = function(start)
		-- (Inside the game's secret work the game's comes back secret: rule
		-- forever.debugstack.secret-in-hook.)
		if secretWork then return SECRET end
		-- (The game's has no "stack traceback:" heading.)
		local text = debug.traceback("", (start or 1) + 1):gsub("^%s*stack traceback:", "")
		-- (The hook's own wrapper is the game's C code there: "[C]".)
		text = text:gsub("\n[^\n]*simcalibrate%.lua:(%d+):[^\n]*", function(line)
			line = tonumber(line)
			if hookLines.from and line >= hookLines.from and line <= hookLines.to then return "\n\t[C]: ?" end
		end)
		return (text:gsub("\n%s*([^\n:]+%.lua):", function(file)
			file = file:gsub("^%./", "")
			if file:find("^Tools/") or file:find("^%[") then return "\n" .. file .. ":" end
			return "\nInterface/AddOns/CinematicDev/" .. file .. ":"
		end))
	end
	UnitFramePortrait_Update = function() end
	local player = w.CreateFrame("Button", "PlayerFrame", UIParent)
	local bar = w.CreateFrame("StatusBar", nil, player)
	rawset(bar, "_key", "healthbar")
	player.healthbar = bar
	-- (A shortcut field to a part deeper down, a texture: the game's
	-- PlayerFrame.portrait.)
	local content = w.CreateFrame("Frame", nil, player)
	rawset(content, "_key", "Content")
	player.Content = content
	local portrait = content:CreateTexture()
	rawset(portrait, "_key", "Portrait")
	content.Portrait = portrait
	player.portrait = portrait
	player:RegisterEvent("UNIT_HEALTH")
	local target = w.CreateFrame("Button", "TargetFrame", UIParent)
	-- (The game can answer IsEventRegistered secret: seen at a questing
	-- minute's end, 2026-12-01.)
	rawset(target, "IsEventRegistered", function() return SECRET end)
end)
-- (Cinematic's entries for them: the test maps the frames it fades. The
-- fresh install's profile fades none, so they're added as its own search
-- adds a frame it found.)
-- (With the frames page off in the fresh install, Cinematic turns them
-- down: then put in its list as its search would have.)
for _, pair in ipairs({ { PlayerFrame, "player" }, { TargetFrame, "target" } }) do
	if not ns.AddFoundFrame(pair[1], pair[2]) then
		ns.managed[#ns.managed + 1] = { frame = pair[1], name = pair[1]:GetName(), group = pair[2], alpha = 1 }
	end
end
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
-- (Numbers, as the game gives: with a real player frame now, its recovery
-- check reads them, and the stand-in's stub table errored on compare.)
UnitHealthMax = function() return 100 end
UnitPower = function() return 100 end
UnitPowerMax = function() return 100 end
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
	if fight and math.random() < 4 * dt then
		wow.Fire("UNIT_HEALTH", "target")
		-- (The game's own calls: its health bar set, the portrait redrawn.)
		PlayerFrame.healthbar:SetValue(80)
		UnitFramePortrait_Update(TargetFrame)
		-- (And Cinematic's own: its fade setting the player frame's alpha.)
		ns.SetFrameAlpha(PlayerFrame, 0.5)
		-- (And one inside the game's secret work, its caller unreadable: the
		-- in-range alpha on the target frame.)
		secretWork = true
		TargetFrame:SetAlpha(0.6)
		secretWork = false
	end
	-- (The game shows the target frame in a fight, hides it out of one.)
	if fight ~= TargetFrame:IsShown() then
		if fight then TargetFrame:Show() else TargetFrame:Hide() end
	end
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
-- (The addon's own errors while it ran: none, or the counts are of a broken run.)
local addonErrors = {}
for _, line in ipairs(ns.db and ns.db.log or {}) do
	if line:find(" ERROR: ") or line:find(" safety: ") then addonErrors[#addonErrors + 1] = line:sub(1, 300) end
end
Check("no errors from Cinematic while it ran", #addonErrors == 0, table.concat(addonErrors, "\n  "))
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
local qmap = cal.quest and cal.quest.frameMap or {}
Check("the game's frames mapped: Cinematic's player frame (a root), its health bar, its events",
	qmap.PlayerFrame and qmap.PlayerFrame.root == "true" and qmap["PlayerFrame.healthbar"]
	and qmap["PlayerFrame.healthbar"].kind == "StatusBar" and (qmap.PlayerFrame.events or ""):find("UNIT_HEALTH") ~= nil,
	qmap.PlayerFrame and qmap.PlayerFrame.events)
Check("the game's calls written: a bar's value, a global with a frame argument",
	cal.quest and Has(cal.quest.lines, "\th\tF:PlayerFrame%.healthbar:SetValue\tn:80$") ~= nil
	and Has(cal.quest.lines, "\th\tUnitFramePortrait_Update\tF:TargetFrame$") ~= nil)
Check("the game showing a mapped frame written", cal.quest and Has(cal.quest.lines, "\ts\tframe:TargetFrame\tshown\t") ~= nil)
Check("Cinematic's own calls left out (its fades), counted", cal.quest and (cal.quest.header.ownCalls or "") ~= ""
	and Has(cal.quest.lines, "\th\tF:PlayerFrame:SetAlpha\t") == nil, cal.quest and cal.quest.header.ownCalls)
Check("a call with a secret stack: no error, written marked (u), counted as caller not said",
	cal.quest and (cal.quest.header.unsureCalls or ""):find("F:TargetFrame:SetAlpha %d") ~= nil
	and Has(cal.quest.lines, "\th\tF:TargetFrame:SetAlpha\t") == nil
	and Has(cal.quest.lines, "\tu\tF:TargetFrame:SetAlpha\t") ~= nil
	and not Has(log, "a secret string value"), cal.quest and cal.quest.header.unsureCalls)
Check("the player frame's shortcut fields mapped: healthbar, portrait (a texture, deeper down)",
	qmap.PlayerFrame and (qmap.PlayerFrame.keys or ""):find("healthbar=PlayerFrame.healthbar", 1, true) ~= nil
	and (qmap.PlayerFrame.keys or ""):find("portrait=PlayerFrame.Content.Portrait", 1, true) ~= nil
	and qmap["PlayerFrame.Content.Portrait"] and qmap["PlayerFrame.Content.Portrait"].kind == "Texture",
	qmap.PlayerFrame and qmap.PlayerFrame.keys)
Check("a status bar's color, value and range mapped", qmap["PlayerFrame.healthbar"]
	and (qmap["PlayerFrame.healthbar"].color or ""):find("^[%d.]+,[%d.]+,[%d.]+,[%d.]+$") ~= nil
	and qmap["PlayerFrame.healthbar"].value ~= nil and (qmap["PlayerFrame.healthbar"].range or ""):find(",") ~= nil,
	qmap["PlayerFrame.healthbar"] and qmap["PlayerFrame.healthbar"].color)
Check("a secret IsEventRegistered answer: no error, counted as not said", qmap.TargetFrame
	and tonumber(qmap.TargetFrame.eventsNotSaid or "") ~= nil and (qmap.TargetFrame.events or "") == "",
	qmap.TargetFrame and qmap.TargetFrame.eventsNotSaid)
Check("why CineMode was off saved (ShouldBeCinematic's code a frame)", cal.quest
	and type(cal.quest.header.cineOff) == "string" and Has(log, "CineMode %d+%% of frames %(off: ") ~= nil,
	cal.quest and cal.quest.header.cineOff)
Check("the mouse focus written", cal.quest and Has(cal.quest.lines, "\ts\tcursor\tfocus\t") ~= nil)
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
-- (The fight minute: its game calls include caller-not-said ones.)
local src = io.open(outDir .. "/calibrate-quest-forever.lua", "r")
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
Check("the bench stands in for the game's frames from the recording's map and replays its calls",
	compared:find("stand%-ins %(the recording's%)") ~= nil
	and compared:find("calls replayed: [1-9]%d* %(recorded; [1-9]%d* of them caller not said") ~= nil,
	compared:match("the game's frames:[^\n]*"))
Check("the frame files written where --out says, the repo's left alone",
	io.open(outDir .. "/blizzard/forever.lua", "r") ~= nil and io.open(outDir .. "/Frames.lua", "r") ~= nil)
os.remove(outDir .. "/blizzard/forever.lua")
os.remove(outDir .. "/Frames.lua")
os.remove(copy)
os.remove("Tools/sim/calibration/calibrate-offline-forever.txt")
os.remove(outDir .. "/calibrate-city-forever.lua")
os.remove(outDir .. "/calibrate-quest-forever.lua")

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
