-- The calibration test, end to end (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/simcalibrate.lua
-- Dev/SimCalibrateTest.lua (/cine debug simcalfight, then simcalcity) on the stand-in game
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
	w.Methods.SetStatusBarTexture = function(self, texture) self._barTexture = texture end
	w.Methods.AddMessage = function() end -- (a chat window's, as the game's)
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
	player.unit = "player" -- (the game's unit frames carry their unit)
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
	-- (A nameplate the game lists: the recorder takes its parts as the
	-- bench's plate template.)
	local plate = w.CreateFrame("Frame", "NamePlate1", UIParent)
	local unitFrame = w.CreateFrame("Button", nil, plate)
	rawset(unitFrame, "_key", "UnitFrame")
	plate.UnitFrame = unitFrame
	local plateBar = w.CreateFrame("StatusBar", nil, unitFrame)
	rawset(plateBar, "_key", "healthBar")
	unitFrame.healthBar = plateBar
	C_NamePlate = C_NamePlate or {}
	C_NamePlate.GetNamePlates = function() return { plate } end
	local target = w.CreateFrame("Button", "TargetFrame", UIParent)
	-- (The game can answer IsEventRegistered secret: seen at a questing
	-- minute's end, 2026-12-01.)
	rawset(target, "IsEventRegistered", function() return SECRET end)
	-- (The minutes' own saved file: the addon CinematicCalibration, load on
	-- demand, as the game's LoadAddOn: true once loaded, its saved table
	-- not there on a first load.)
	C_AddOns.LoadAddOn = function(name)
		if name ~= "CinematicCalibration" then return false, "MISSING" end
		calibrationLoads = (calibrationLoads or 0) + 1
		return true
	end
	C_AddOns.IsAddOnLoaded = function(name) return name == "CinematicCalibration" and (calibrationLoads or 0) > 0 end
end)
Check("at login the minutes' saved file stays out (nothing to move, no calibration run)",
	(calibrationLoads or 0) == 0 and rawget(_G, "CinematicCalibrationDB") == nil, calibrationLoads)
-- (The minutes in CinematicDB, as before 2026-12-03: moved over once, the
-- store's own newer minute of the same name kept.)
CinematicDB.simCalibration = { old = { header = { name = "old" } }, both = { header = { name = "both, old" } } }
rawset(_G, "CinematicCalibrationDB", nil)
local function MoveFirst()
	ns.SimCalibrationMinutes().both = { header = { name = "both, new" } }
	ns.SimCalibrationMove()
end
MoveFirst()
local moved = rawget(_G, "CinematicCalibrationDB") and CinematicCalibrationDB.simCalibration or {}
Check("the old minutes moved out of CinematicDB into CinematicCalibrationDB, the store's own kept",
	CinematicDB.simCalibration == nil and moved.old ~= nil and moved.both and moved.both.header.name == "both, new"
	and tostring(CinematicDB.simCalibrationMoved):find("1 minutes moved to CinematicCalibration, 1 already there") ~= nil,
	CinematicDB.simCalibrationMoved)
moved.old, moved.both = nil, nil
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
-- (A fresh install fades nothing, and then the frames pass rests and lets
-- every entry go, since 2026-12-03: the minutes had no frame to map. Kept on,
-- as for a player with a row that fades.)
ns.frameForceOn = true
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

ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
local t = 0
-- (A Show from Cinematic's own file, as its tooltip code shows GameTooltip
-- again to resize it: the stack names Interface/AddOns/CinematicDev/.)
local OwnShow = loadstring("local frame = ... frame:Show()", "@UI/TooltipParts.lua")
local cShowAt -- (the city minute: the game shows a hidden frame from C, then Cinematic calls Show on it)
-- (simcalturn's walk step: you auto-run, 3 yards a second along y while walking.)
local walking, walkY = false, 0
IsPlayerMoving = function() return walking end
UnitPosition = function(unit) if unit == "player" then return walkY, 0, 0, 0 end end
local function World(dt)
	t = t + dt
	if walking then walkY = walkY + 3 * dt end
	if cShowAt and t >= cShowAt then
		cShowAt = nil
		rawset(PlayerFrame.Content, "_shown", true)
		OwnShow(PlayerFrame.Content)
	end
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
		-- (A line the game adds to a mapped frame's window: loot, XP, system.)
		TargetFrame:AddMessage("Mob loots Linen Cloth")
		-- (An aura change with its table, as the game's UNIT_AURA sends.)
		wow.Fire("UNIT_AURA", "player", { isFullUpdate = false, updatedAuraInstanceIDs = { 7 } })
		-- (The game's own calls: its health bar set, the portrait redrawn.)
		PlayerFrame.healthbar:SetValue(80)
		PlayerFrame.healthbar:SetStatusBarTexture("bar")
		UnitFramePortrait_Update(TargetFrame)
		-- (And Cinematic's own: its fade setting the player frame's alpha.)
		ns.SetFrameAlpha(PlayerFrame, 0.5)
		-- (And one inside the game's secret work, its caller unreadable: the
		-- in-range alpha on the target frame.)
		secretWork = true
		TargetFrame:SetAlpha(0.6)
		secretWork = false
	end
	-- (A frame the game hides from its C code: no Hide call for a hook.)
	if fight and t > 1 then rawset(PlayerFrame.Content, "_shown", false) end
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
ns.simCalibrateGarbageSeconds = 3 -- (the garbage by row window after each minute, short too)
-- (Two tests, one place each: the fight minute, then the city's.)
local function RunMinute(command, fighting, onTick)
	ns.HandleSlash(command)
	local clicked = false
	for _ = 1, 3000 do
		Advance(0.5)
		local run = ns.TestKit.Running()
		if not run then break end
		if onTick then onTick(run) end
		local buttons = run.buttons or {}
		if not clicked and buttons.Ready then
			clicked = true
			fight = fighting
			wow.Fire(fighting and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
			Click(buttons.Ready)
			if command == "debug simcalcity" then cShowAt = t + 1 end
		end
	end
	if fight then
		fight = false
		wow.Fire("PLAYER_REGEN_ENABLED")
	end
end
RunMinute("debug simcalfight", true)
RunMinute("debug simcalcity", false)
RunMinute("debug simcalstill", false)
fight = false
-- (The turning minute and the calls' costs: the camera's turning seen, as the
-- game's MoveView calls; one plate up and 2 a second here, the crowd's 20+
-- asked for in the game.)
local turnCalls, turningNow = 0, nil
MoveViewLeftStart = function() turnCalls, turningNow = turnCalls + 1, "left" end
MoveViewRightStart = function() turnCalls, turningNow = turnCalls + 1, "right" end
MoveViewLeftStop = function() if turningNow == "left" then turningNow = nil end end
MoveViewRightStop = function() if turningNow == "right" then turningNow = nil end end
ns.simCalTurnPlates = 1
-- (The walk step: you press auto-run at its prompt, and stop at its last one, after its result line.)
local walkStarted, walkStopped = false, false
-- (The stillwalk step: Ready clicked standing, auto-run pressed once the still half is logged, stopped after the
-- side by side.)
local streetReady, streetMoved, streetStopped, streetStillMoving = false, false, false, nil
RunMinute("debug simcalturn", false, function(run)
	if run.step and run.step.key == "stillwalk" then
		local log = CinematicDB.simCalTurnTestLog or {}
		local buttons = run.buttons or {}
		if not streetReady and buttons.Ready then
			streetReady = true
			Click(buttons.Ready)
		elseif streetReady and not streetMoved and Has(log, "simcal streetstill|situation ") then
			streetMoved, walking = true, true
		elseif streetMoved and walking and Has(log, "simcal stillwalk|") then
			walking, streetStopped = false, true
		end
		if streetReady and not streetMoved and streetStillMoving == nil and walking then streetStillMoving = true end
		return
	end
	if not (run.step and run.step.key == "walk") then return end
	if not walkStarted then
		walkStarted, walking = true, true
	elseif walking and Has(CinematicDB.simCalTurnTestLog or {}, "simcal walk|") then
		walking, walkStopped = false, true
	end
end)
ns.simCalTurnPlates = nil
fight = false
-- (simhere: anywhere, a new minute each run, the three newest kept; four
-- older ones put in first, so one goes.)
local turnCallsBeforeHere = turnCalls
for _, key in ipairs({ "here-0101-0000", "here-0101-0001", "here-0101-0002" }) do
	ns.SimCalibrationMinutes()[key] = { header = { name = key }, lines = {}, frames = {} }
end
-- (Whether the collector was left stopped: Lua 5.1 can't say, so its stops
-- and restarts are watched while simhere runs.)
local realCollect, collectorStopped = collectgarbage, false
collectgarbage = function(option, ...)
	if option == "stop" then collectorStopped = true elseif option == "restart" then collectorStopped = false end
	return realCollect(option, ...)
end
RunMinute("debug simhere", false)
collectgarbage = realCollect
fight = false
-- (The addon's own errors while it ran: none, or the counts are of a broken run.)
local addonErrors = {}
for _, line in ipairs(ns.db and ns.db.log or {}) do
	if line:find(" ERROR: ") or line:find(" safety: ") then addonErrors[#addonErrors + 1] = line:sub(1, 300) end
end
Check("no errors from Cinematic while it ran", #addonErrors == 0, table.concat(addonErrors, "\n  "))
-- (Both tests' logs, one after the other, for the checks below.)
local fightLog, cityLog = CinematicDB.simCalFightTestLog or {}, CinematicDB.simCalCityTestLog or {}
Check("each test records its own place: the fight test the quest minute, the city test the city's",
	Has(fightLog, "simcal quest|") ~= nil and Has(fightLog, "simcal city|") == nil
	and Has(cityLog, "simcal city|") ~= nil and Has(cityLog, "simcal quest|") == nil)
-- (The standing-still minute of a perf run: its own test and key, its Ready
-- prompt saying who and where you are.)
local stillLog = CinematicDB.simCalStillTestLog or {}
-- (The minutes: in their own saved file, none left in CinematicDB.)
local cal = rawget(_G, "CinematicCalibrationDB") and CinematicCalibrationDB.simCalibration or {}
Check("the minutes saved in CinematicCalibrationDB, not CinematicDB", next(cal) ~= nil
	and CinematicDB.simCalibration == nil)
Check("the standing-still test records its own minute (\"still\"), the city's left as it was",
	Has(stillLog, "simcal still|") ~= nil and Has(stillLog, "simcal city|") == nil and Has(stillLog, "DONE: ") ~= nil
	and cal.still ~= nil and cal.city ~= nil, Has(stillLog, "DONE: "))
Check("its Ready prompt says who and where you are", Has(stillLog, "You are now: level ") ~= nil,
	Has(stillLog, "You are now"))
local log = {}
for _, line in ipairs(fightLog) do log[#log + 1] = line end
for _, line in ipairs(cityLog) do log[#log + 1] = line end
for _, line in ipairs(stillLog) do log[#log + 1] = line end
Check("both finished DONE", Has(fightLog, "DONE: ") ~= nil and Has(cityLog, "DONE: ") ~= nil,
	tostring(Has(fightLog, "DONE: ")) .. " / " .. tostring(Has(cityLog, "DONE: ")))
Check("the fight list's rows saved a second into the fight (rule, cine, fight, hold)",
	cal.quest
	and tostring(cal.quest.header.fightRows or ""):find("^[%w]+=[01%-!],[01%-!],[01%-!],[01%-!]") ~= nil
	and tonumber(cal.quest.header.fightRowsAt) ~= nil,
	cal.quest and tostring(cal.quest.header.fightRows):sub(1, 80))
Check("the city minute after the fight: how long since it ended saved (sinceFight)",
	cal.city and tonumber(cal.city.header.sinceFight) ~= nil, cal.city and cal.city.header.sinceFight)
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
	-- (Its garbage by row right after it, the stream stopped: logged and kept in the header.)
	local kept = 0
	for _ in pairs(rec and rec.header.gameKb or {}) do kept = kept + 1 end
	Check(key .. ": its garbage by row logged and kept in the header", Has(log, "^[%d:]+%s+" .. key
		.. ", garbage by row %(collection paused") ~= nil and kept > 0 and tonumber(rec.header.gameKbFps) ~= nil,
		kept .. " rows")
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
Check("the first nameplate's parts saved as the plate template (relative paths, its fields)", (function()
	local pm = cal.quest and cal.quest.plateMap or {}
	return pm["."] ~= nil and pm.UnitFrame and pm.UnitFrame.parent == "." and pm["UnitFrame.healthBar"]
		and pm["UnitFrame.healthBar"].kind == "StatusBar" and (pm["."].keys or ""):find("UnitFrame=UnitFrame", 1, true) ~= nil
end)(), cal.quest and cal.quest.plateMap and cal.quest.plateMap["."] and cal.quest.plateMap["."].keys)
Check("a frame shown or hidden with no Show or Hide call still written (the snapshot looks)",
	cal.quest and Has(cal.quest.lines, "\ts\tframe:PlayerFrame%.Content\tshown\tfalse") ~= nil)
-- (here-1203-0524, 2026-12-03: GameTooltip's show was noted under a call
-- taken for Cinematic's and never written; the bench never showed it.)
Check("a frame the game showed from C, then Cinematic's own Show on it: still written as the game's",
	cal.city and Has(cal.city.lines, "\ts\tframe:PlayerFrame%.Content\tshown\ttrue") ~= nil)
Check("the game's chat window lines written (AddMessage)", cal.quest
	and Has(cal.quest.lines, "\t[hu]\tF:TargetFrame:AddMessage\ts:Mob loots") ~= nil)
Check("an event's table argument written as JSON (UNIT_AURA's updateInfo)", cal.quest
	and Has(cal.quest.lines, '\te\tUNIT_AURA\ts:player\tj:{.*"updatedAuraInstanceIDs":%[7%]') ~= nil,
	cal.quest and Has(cal.quest.lines, "\te\tUNIT_AURA\t"))
Check("a unit frame's unit mapped, a bar's texture sets written", qmap.PlayerFrame and qmap.PlayerFrame.unit == "player"
	and Has(cal.quest.lines, "\t[hu]\tF:PlayerFrame%.healthbar:SetStatusBarTexture\t") ~= nil,
	qmap.PlayerFrame and qmap.PlayerFrame.unit)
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
-- (simcalturn: the costs step's lines and table, the turning minute saved as
-- "turn" with its profiled rows and the costs in its header, the camera
-- turned in bursts and stopped after, the minute's length put back.)
do
	local turnLog = CinematicDB.simCalTurnTestLog or {}
	local turn = cal.turn
	local h = turn and turn.header or {}
	local costs = CinematicDB.simCalCosts
	Check("simcalturn finished DONE, no FAIL", Has(turnLog, "DONE: ") ~= nil and not Has(turnLog, "verdict FAIL"),
		Has(turnLog, "verdict FAIL") or Has(turnLog, "DONE: "))
	Check("simcalturn: the Lua probe and every call kind logged", Has(turnLog, "simcal lua probe|") ~= nil
		and Has(turnLog, "simcal cost|SetFont|") and Has(turnLog, "simcal cost|SetFontObject|")
		and Has(turnLog, "simcal cost|Show/Hide|") and Has(turnLog, "simcal cost|ClearAllPoints|")
		and Has(turnLog, "simcal cost|read game|") ~= nil, Has(turnLog, "simcal cost|"))
	Check("simcalturn: the costs kept (CinematicDB.simCalCosts) and in the minute's header", type(costs) == "table"
		and type(costs.calls) == "table" and costs.calls.SetFont and costs.calls.Hide == costs.calls.Show
		and tonumber(costs.luaProbeMs) ~= nil and type(h.callCosts) == "table")
	Check("simcalturn: the minute saved as \"turn\", recorded (lines, frames)", turn and #turn.lines > 10
		and #turn.frames > 20, turn and (#turn.lines .. " lines, " .. #turn.frames .. " frames"))
	Check("simcalturn: the profiled turning rows kept (gameMs) with the game's ms a frame",
		type(h.gameMs) == "table" and next(h.gameMs) ~= nil and tonumber(h.gameMsFps) ~= nil
		and tonumber(h.gameMsUs) ~= nil and Has(turnLog, "simcal turn profiled|") ~= nil, Has(turnLog, "simcal turn profiled"))
	Check("simcalturn: the camera turned in bursts and stopped after", turnCalls >= 2 and turningNow == nil
		and (h.turning or ""):find("bursts") ~= nil, ("%d starts, now %s; %s"):format(turnCalls, tostring(turningNow),
		tostring(h.turning)))
	Check("simcalturn: the minute's length put back as it was", ns.simCalibrateSeconds == 5
		and ns.simCalibrateSecondsTurn == nil, tostring(ns.simCalibrateSeconds))
	-- (The walk step: started on your auto-run, saved as "walkturn" with what it held, the camera turned and
	-- stopped, the garbage window's length put back, and it waited for you to stop.)
	local walk = cal.walkturn
	local w = walk and walk.header or {}
	Check("simcalturn walk: started when you moved (its wait woke on moving)", walkStarted
		and Has(turnLog, "got it after [%d.]+ s: \"moving\"") ~= nil, Has(turnLog, "got it after [%d.]+ s: \"m"))
	Check("simcalturn walk: the minute saved as \"walkturn\", recorded (lines, frames)", walk and #walk.lines > 10
		and #walk.frames > 20, walk and (#walk.lines .. " lines, " .. #walk.frames .. " frames"))
	Check("simcalturn walk: its situation moving and turning, the yards walked in its header",
		(w.situation or ""):find("moving", 1, true) and (w.situation or ""):find("turning", 1, true)
		and (tonumber((w.walking or ""):match("(%d+) yards")) or 0) > 10, tostring(w.situation) .. "; " .. tostring(w.walking))
	Check("simcalturn walk: the profiled rows and the costs in its header", type(w.gameMs) == "table"
		and next(w.gameMs) ~= nil and type(w.callCosts) == "table" and (w.turning or ""):find("auto%-running") ~= nil)
	Check("simcalturn walk: the moving verdict passed, the plates logged (not a verdict: the minute as you play)",
		Has(turnLog, "verdict PASS walk: walking: moving") ~= nil and Has(turnLog, "simcal walk plates|came or went") ~= nil
		and not Has(turnLog, "verdict %u+ walk: plates"), Has(turnLog, "simcal walk plates|"))
	-- (Every minute says its nameplate settings and the friendly player plates rule; the walk's at its end too.)
	local settingsOk = true
	for key, minute in pairs(cal) do
		local s = type(minute) == "table" and minute.header and minute.header.plateSettings
		if type(key) == "string" and #(minute.lines or {}) > 0 and not (s and s:find("nameplateShowFriendlyPlayers=", 1, true)
			and s:find("friendly player plates rule ", 1, true)) then
			settingsOk = false
			print("  no plate settings in " .. key)
		end
	end
	Check("every minute saved its nameplate settings and the friendly player plates rule; the walk's at its end too",
		settingsOk and (w.plateSettingsEnd or ""):find("nameplateShowAll=", 1, true) ~= nil
		and Has(turnLog, "simcal walkturn plate settings|") ~= nil, w.plateSettings)
	Check("simcalturn walk: waited for you to stop auto-run, the camera stopped", walkStopped
		and Has(turnLog, "got it after [%d.]+ s: \"stopped\"") ~= nil and turningNow == nil, tostring(walkStopped))
	Check("simcalturn walk: the garbage window's length put back", ns.simCalibrateGarbageSeconds == 3,
		tostring(ns.simCalibrateGarbageSeconds))
	-- (stillwalk, 2026-12-04: two minutes on one street, "streetstill" standing and "streetwalk" moving, each with
	-- its profiled rows, then the rows side by side; still while standing, moving after auto-run.)
	local ss, sw = cal.streetstill, cal.streetwalk
	local hs, hw = ss and ss.header or {}, sw and sw.header or {}
	Check("simcalturn stillwalk: Ready clicked standing, auto-run after the still half, stopped at the end",
		streetReady and streetMoved and streetStopped and streetStillMoving == nil, ("%s %s %s"):format(
		tostring(streetReady), tostring(streetMoved), tostring(streetStopped)))
	Check("simcalturn stillwalk: both minutes saved, recorded, with their profiled rows", ss and sw and #ss.lines > 10
		and #sw.lines > 10 and type(hs.gameMs) == "table" and next(hs.gameMs) ~= nil and type(hw.gameMs) == "table"
		and next(hw.gameMs) ~= nil and tonumber(hs.gameMsUs) ~= nil and tonumber(hw.gameMsUs) ~= nil,
		ss and sw and (#ss.lines .. " / " .. #sw.lines .. " lines"))
	Check("simcalturn stillwalk: situations still and moving (no turning)", (hs.situation or ""):find("still", 1, true)
		and not (hs.situation or ""):find("moving", 1, true) and (hw.situation or ""):find("moving", 1, true)
		and not (hw.situation or ""):find("turning", 1, true), tostring(hs.situation) .. " / " .. tostring(hw.situation))
	Check("simcalturn stillwalk: both verdicts passed and the side by side logged",
		Has(turnLog, "verdict PASS stillwalk: streetstill: still") ~= nil and Has(turnLog, "verdict PASS stillwalk: streetwalk: moving") ~= nil
		and Has(turnLog, "simcal stillwalk|still: us ") ~= nil and Has(turnLog, "verdict PASS stillwalk: stillwalk: %d+ rows") ~= nil,
		("%s || %s || %s"):format(tostring((Has(turnLog, "verdict %u+ stillwalk: streetstill: [sm]"))),
		tostring((Has(turnLog, "verdict %u+ stillwalk: streetwalk: m"))), tostring((Has(turnLog, "verdict %u+ stillwalk: stillwalk:")))))
	-- (2026-12-04, the user's druid spikes in the open world: each half logs its worst frame and frames over
	-- 16.7/33.4 ms, the tracking on (Find Minerals...) and the minimap sweep's counts; the side by side both halves'.)
	Check("simcalturn stillwalk: frames, tracking and sweep logged for each half",
		Has(turnLog, "simcal streetstill game frames|worst frame ") ~= nil and Has(turnLog, "simcal streetwalk game frames|worst frame ") ~= nil
		and Has(turnLog, "simcal streetwalk tracking|") ~= nil and Has(turnLog, "simcal stillwalk game frames|still: worst ") ~= nil
		and (tostring(hw.gameFrames or "")):find("over 16.7 ms", 1, true) ~= nil and type(hw.tracking) == "string",
		("%s || %s || %s"):format(tostring((Has(turnLog, "simcal streetwalk game frames|"))),
		tostring((Has(turnLog, "simcal streetwalk tracking|"))), tostring(hw.tracking)))
	Check("simcalturn stillwalk: why the frames pass ran logged for each half",
		Has(turnLog, "simcal streetstill pass|ran a second by why: ") ~= nil
		and Has(turnLog, "simcal streetwalk pass|ran a second by why: ") ~= nil,
		tostring((Has(turnLog, "simcal streetwalk pass|"))))
	Check("simcalturn stillwalk: the lengths put back", ns.simCalibrateSeconds == 5 and ns.simCalibrateGarbageSeconds == 3
		and ns.simCalibrateSecondsTurn == nil)
end
-- (simhere: the scripts probe and the frames it maps logged, a new "here-"
-- minute saved with what it held (situation, turning from half way), the
-- camera turned and stopped, the oldest of four here-minutes dropped.)
do
	local hereLog = CinematicDB.simHereTestLog or {}
	Check("simhere finished DONE, no FAIL", Has(hereLog, "DONE: ") ~= nil and not Has(hereLog, "verdict FAIL"),
		Has(hereLog, "verdict FAIL") or Has(hereLog, "DONE: "))
	Check("simhere: the OnShow/OnHide probe and the extra frames logged", Has(hereLog, "simhere scripts|C:Hide under hidden P=") ~= nil
		and Has(hereLog, "simhere extra frames|have: ") ~= nil, Has(hereLog, "simhere scripts|"))
	local keys = {}
	for key in pairs(cal) do
		if type(key) == "string" and key:find("^here%-") then keys[#keys + 1] = key end
	end
	table.sort(keys)
	local newest = keys[#keys] and cal[keys[#keys]]
	local h = newest and newest.header or {}
	Check("simhere: a new here- minute saved with its situation, turning from half way", newest ~= nil
		and keys[#keys] ~= "here-0101-0002" and #newest.lines > 10 and (h.situation or ""):find("turning") ~= nil
		and (h.turning or ""):find("^from ") ~= nil and (h.phases or "") ~= "", ("%s: %s; %s"):format(
		tostring(keys[#keys]), tostring(h.situation), tostring(h.turning)))
	-- (Every garbage row in the header, not the logged top 30 only: keyed by
	-- name, so two rows of one name under different parents are one.)
	local keptRows = 0
	for _ in pairs(h.gameKb or {}) do keptRows = keptRows + 1 end
	local loggedRows = tonumber((Has(hereLog, "garbage by row logged %(%d+ rows") or ""):match("logged %((%d+) rows"))
	Check("simhere: every garbage row kept in the header (past the 30 logged)", loggedRows ~= nil and loggedRows > 30
		and keptRows > 30 and keptRows <= loggedRows,
		("%d kept, %s counted"):format(keptRows, tostring(loggedRows)))
	Check("simhere: the three newest here-minutes kept, the oldest dropped", #keys == 3 and keys[1] == "here-0101-0001",
		table.concat(keys, ", "))
	Check("simhere: the camera turned and stopped after", turnCalls > turnCallsBeforeHere and turningNow == nil,
		("%d starts, now %s"):format(turnCalls - turnCallsBeforeHere, tostring(turningNow)))
	Check("simhere: the minute's length put back", ns.simCalibrateSeconds == 5, tostring(ns.simCalibrateSeconds))
	-- (Its last step: the frames pass's death and minimap part, call by call,
	-- the prey check forced, the settings that reach each; the collector
	-- running again after.)
	local parts = 0
	for _, line in ipairs(hereLog) do
		if line:find("simhere part|", 1, true) and line:find(" KB a call|", 1, true) then parts = parts + 1 end
	end
	Check("simhere: the death and minimap part's calls timed one by one, the prey check forced, the settings logged",
		parts == 12 and Has(hereLog, "simhere part|IsHuntingPrey forced|") ~= nil
		and Has(hereLog, "simhere part|GetAllWidgetsBySetID, the 4 sets %(game call%)|") ~= nil
		and Has(hereLog, "simhere parts settings|minimapIndoors ") ~= nil and not collectorStopped,
		("%d parts; %s"):format(parts, tostring(Has(hereLog, "simhere part|"))))
end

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
-- (As the game saves them: the minutes in the store's file, the settings in the dev copy's.)
f:write("CinematicCalibrationDB = " .. Serialize({ simCalibration = cal }) .. "\n")
f:write("CinematicDB = " .. Serialize({ liveProfile = CinematicDB.liveProfile }) .. "\n")
f:close()
local said = io.popen(('python -I Tools/sim/convert.py --calibration --file "%s" --out "%s" 2>&1'):format(sv, outDir)):read("*a")
Check("converted: calibrate-city and calibrate-quest", said:find("calibrate-city", 1, true) ~= nil
	and said:find("calibrate-quest", 1, true) ~= nil, said)
local scenario = io.open(outDir .. "/calibrate-city-forever.lua", "r") and dofile(outDir .. "/calibrate-city-forever.lua")
Check("the scenario carries the game's counts", scenario and type(scenario.header.gameCalls) == "table"
	and scenario.header.calibration == "game")
Check("the scenario carries the minute's garbage by row", scenario and type(scenario.header.gameKb) == "table"
	and next(scenario.header.gameKb) ~= nil)
-- (garbage.lua with no log: the minute's own rows, set beside the bench's.)
do
	local pipe = io.popen(('python -I Tools/offline/run.py Tools/sim/garbage.lua "%s" --saved none 2>&1'):format(outDir
		.. "/calibrate-city-forever.lua"))
	local out = pipe:read("*a")
	pipe:close()
	Check("garbage.lua sets the bench's rows against the minute's own", out:find("the minute's own garbage by row", 1, true)
		~= nil and out:find("rows within 2x a call", 1, true) ~= nil, out:sub(1, 300))
end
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
local report = ""
local reportFile = io.open("Tools/sim/calibration/calibrate-offline-forever.txt", "r")
if reportFile then report = reportFile:read("*a") reportFile:close() end
-- (How many differ isn't weighed here: the stand-in's game side runs a fresh
-- install's profile, the bench your saved settings.)
Check("the fight list's rows compared at that moment on the bench",
	report:find("fight list rows at [%d.]+ s %(rule,cine,fight,hold%): %d+ of [1-9]%d* differ") ~= nil
	and not report:find("the bench never got there", 1, true),
	report:match("fight list rows[^\n]*"))
Check("the frame files written where --out says, the repo's left alone",
	io.open(outDir .. "/blizzard/forever.lua", "r") ~= nil and io.open(outDir .. "/Frames.lua", "r") ~= nil)
do
	local path = outDir .. "/calibrate-turn-forever.lua"
	local turn = io.open(path, "r") and dofile(path)
	local h = turn and turn.header or {}
	Check("converted: calibrate-turn, carrying its profiled rows and the calls' costs", type(h.gameMs) == "table"
		and next(h.gameMs) ~= nil and type(h.callCosts) == "table" and type(h.callCosts.calls) == "table"
		and h.callCosts.calls.SetFont ~= nil, said)
end
os.remove(outDir .. "/blizzard/forever.lua")
os.remove(outDir .. "/Frames.lua")
os.remove(copy)
os.remove("Tools/sim/calibration/calibrate-offline-forever.txt")
os.remove(outDir .. "/calibrate-city-forever.lua")
os.remove(outDir .. "/calibrate-quest-forever.lua")
os.remove(outDir .. "/calibrate-turn-forever.lua")
os.remove(outDir .. "/calibrate-still-forever.lua")

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
